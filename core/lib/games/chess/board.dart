import 'dart:typed_data';

import 'geometry.dart';
import 'pieces.dart';
import 'zobrist.dart';

/// The bits of a generated move that are the saved move code (docs/games/chess.md §5): from,
/// to and promotion. The flags above them tell [Board.make] what kind of move it is, so it
/// never has to work it out.
const moveCodeMask = 0x7FFF;
const enPassantFlag = 1 << 15;
const castlingFlag = 1 << 16;
const doubleStepFlag = 1 << 17;

/// Room for the legal moves of one position: no chess position has more than 218.
const maxMoves = 256;

/// For each square, the castling rights that survive a move from or to it (sheet §3): a king
/// or rook leaving home, or a rook captured there, loses its rights for good.
final Uint8List _castlingKept = () {
  final kept = Uint8List(64)..fillRange(0, 64, allCastling);
  kept[4] = allCastling & ~(whiteKingSide | whiteQueenSide);
  kept[7] = allCastling & ~whiteKingSide;
  kept[0] = allCastling & ~whiteQueenSide;
  kept[60] = allCastling & ~(blackKingSide | blackQueenSide);
  kept[63] = allCastling & ~blackKingSide;
  kept[56] = allCastling & ~blackQueenSide;
  return kept;
}();

/// A mutable chess position for fast search: the one board that legal move generation, perft
/// and the bot use. [make] and [unmake] change it in place and keep its position [key] up to
/// date move by move, so a search of a million nodes allocates nothing.
///
/// The immutable game state (`ChessState`) sits on top: `ChessRules` copies a state into a
/// board, plays or generates there, and copies the result back. The board trusts its input:
/// one king per side, castling rights only with king and rook at home, an en-passant square
/// only behind a pawn that just made a double step. `boardFromFen` and the rules guarantee it.
final class Board {
  /// The position with [squares] (copied; sheet §3's numbering) and these fields.
  Board(
    List<int> squares, {
    required bool whiteToMove,
    required int castling,
    required int enPassant,
    required this._quiet,
  }) : squares = Uint8List.fromList(squares),
       _side = whiteToMove ? 0 : black,
       _castling = castling,
       _enPassant = enPassant,
       _key = positionKey(
         squares,
         whiteToMove: whiteToMove,
         castling: castling,
         enPassant: enPassant,
       ) {
    assert(squares.length == 64);
    _whiteKing = this.squares.indexOf(king);
    _blackKing = this.squares.indexOf(black | king);
    assert(_whiteKing >= 0 && _blackKing >= 0, 'one king per side');
  }

  /// The piece on each square, 0–63. Read it, never write it: [make] and [unmake] own it.
  final Uint8List squares;

  int _side;
  int _castling;
  int _enPassant;
  int _quiet;
  int _key;
  int _whiteKing = 0;
  int _blackKing = 0;

  // The undo stack, one entry per move made: the move, the key before it, and what it
  // overwrote (captured piece, castling, en passant + 1, quiet), packed into one int.
  int _ply = 0;
  Int32List _moves = Int32List(64);
  Int64List _keys = Int64List(64);
  Int64List _undo = Int64List(64);

  // The geometry and key tables as fields: reading a field is cheaper in the hot loops than
  // a lazily initialised top-level.
  final Int16List _knightStart = knightStart;
  final Int8List _knightTargets = knightTargets;
  final Int16List _kingStart = kingStart;
  final Int8List _kingTargets = kingTargets;
  final Int16List _rayStart = rayStart;
  final Int8List _raySquares = raySquares;
  final Int64List _zPieces = zobristPieces;
  final Int64List _zCastling = zobristCastling;
  final Int64List _zEnPassant = zobristEnPassant;
  final int _zBlack = zobristBlackToMove;
  final Uint8List _kept = _castlingKept;

  // Pinned pieces found by [generate]: at most eight, one per direction from the king.
  final Int32List _pinSquare = Int32List(8);
  final Int32List _pinDirection = Int32List(8);

  bool get whiteToMove => _side == 0;
  int get castling => _castling;

  /// The square a pawn just passed over, when an enemy pawn stands next to it (sheet §3), or -1.
  int get enPassant => _enPassant;

  /// Plies since the last capture or pawn move.
  int get quiet => _quiet;

  /// The position key (sheet §3).
  int get key => _key;

  /// How many moves have been made and not unmade.
  int get ply => _ply;

  /// Whether the side to move is in check.
  bool get inCheck =>
      _side == 0 ? _attacked(_whiteKing, black) : _attacked(_blackKing, 0);

  /// Whether [square] is attacked by a piece of the given side, as the board stands.
  bool isAttacked(int square, {required bool byWhite}) =>
      _attacked(square, byWhite ? 0 : black);

  /// The move [code] (from, to, promotion) with the flags [make] needs, read off the board.
  /// For a code [generate] made, this gives back exactly what it made.
  int withFlags(int code) {
    final from = code & 63;
    final to = (code >> 6) & 63;
    final type = squares[from] & 7;
    final step = (to - from).abs();
    if (type == pawn) {
      if (to == _enPassant) return code | enPassantFlag;
      if (step == 16) return code | doubleStepFlag;
    } else if (type == king && step == 2) {
      return code | castlingFlag;
    }
    return code;
  }

  /// Plays [move], a move [generate] made (or [withFlags] gave), in place.
  void make(int move) {
    if (_ply == _moves.length) _grow();
    final sq = squares;
    final z = _zPieces;
    final from = move & 63;
    final to = (move >> 6) & 63;
    final piece = sq[from];
    final target = sq[to];
    final enPassant = _enPassant;
    _moves[_ply] = move;
    _keys[_ply] = _key;
    _undo[_ply] = target | _castling << 4 | (enPassant + 1) << 8 | _quiet << 16;
    _ply++;

    var key = _key ^ _zBlack;
    if (enPassant >= 0) key ^= _zEnPassant[enPassant & 7];
    key ^= z[piece << 6 | from] ^ z[target << 6 | to];
    sq[from] = empty;
    final promotion = (move >> 12) & 7;
    final placed = promotion == 0 ? piece : (piece & black) | (promotion + 1);
    sq[to] = placed;
    key ^= z[placed << 6 | to];

    var quiet = target == empty ? _quiet + 1 : 0;
    var nextEnPassant = -1;
    final type = piece & 7;
    if (type == pawn) {
      quiet = 0;
      if (move & enPassantFlag != 0) {
        // The captured pawn stands beside the moving one, one rank back from the target.
        final captured = to ^ 8;
        key ^= z[sq[captured] << 6 | captured];
        sq[captured] = empty;
      } else if (move & doubleStepFlag != 0) {
        final enemyPawn = piece ^ black;
        final file = to & 7;
        if ((file > 0 && sq[to - 1] == enemyPawn) ||
            (file < 7 && sq[to + 1] == enemyPawn)) {
          nextEnPassant = (from + to) >> 1;
          key ^= _zEnPassant[file];
        }
      }
    } else if (type == king) {
      if (_side == 0) {
        _whiteKing = to;
      } else {
        _blackKing = to;
      }
      if (move & castlingFlag != 0) {
        final (rookFrom, rookTo) = to > from
            ? (from + 3, from + 1)
            : (from - 4, from - 1);
        final rookPiece = sq[rookFrom];
        sq[rookFrom] = empty;
        sq[rookTo] = rookPiece;
        key ^= z[rookPiece << 6 | rookFrom] ^ z[rookPiece << 6 | rookTo];
      }
    }

    final castling = _castling & _kept[from] & _kept[to];
    if (castling != _castling) {
      key ^= _zCastling[_castling] ^ _zCastling[castling];
      _castling = castling;
    }
    _enPassant = nextEnPassant;
    _quiet = quiet;
    _side ^= black;
    _key = key;
  }

  /// Takes back the last move [make] played.
  void unmake() {
    assert(_ply > 0, 'a move to take back');
    final ply = --_ply;
    final move = _moves[ply];
    final undo = _undo[ply];
    final sq = squares;
    final from = move & 63;
    final to = (move >> 6) & 63;
    _side ^= black;
    final us = _side;
    final piece = (move >> 12) & 7 == 0 ? sq[to] : us | pawn;
    sq[from] = piece;
    sq[to] = undo & 15;
    if (move & enPassantFlag != 0) {
      sq[to ^ 8] = (us ^ black) | pawn;
    } else if (move & castlingFlag != 0) {
      final (rookFrom, rookTo) = to > from
          ? (from + 3, from + 1)
          : (from - 4, from - 1);
      sq[rookFrom] = sq[rookTo];
      sq[rookTo] = empty;
    }
    if (piece & 7 == king) {
      if (us == 0) {
        _whiteKing = from;
      } else {
        _blackKing = from;
      }
    }
    _castling = (undo >> 4) & 15;
    _enPassant = ((undo >> 8) & 127) - 1;
    _quiet = undo >> 16;
    _key = _keys[ply];
  }

  void _grow() {
    final size = _moves.length * 2;
    _moves = Int32List(size)..setAll(0, _moves);
    _keys = Int64List(size)..setAll(0, _keys);
    _undo = Int64List(size)..setAll(0, _undo);
  }

  /// Writes every legal move of the side to move into [out] from index [start] and returns the
  /// index after the last one. [out] needs room for [maxMoves] from [start].
  ///
  /// Legal, not pseudo-legal: it finds the checks and pins first, so each move it writes is
  /// one the rules allow, and a count of 0 is mate or stalemate. Only en passant, which can
  /// uncover the king along the rank of both pawns, is tried on the board before it is kept.
  int generate(Int32List out, int start) {
    final sq = squares;
    final us = _side;
    final them = us ^ black;
    final kingSquare = us == 0 ? _whiteKing : _blackKing;
    final rays = _raySquares;
    final rayStart = _rayStart;
    var n = start;

    // Checks and pins, from the king outwards. A check mask holds the squares a piece may move
    // to to stop the check: the checker and, for a slider, the squares between.
    var checkers = 0;
    var checkMask = 0;
    var pins = 0;
    for (var d = 0; d < 8; d++) {
      final slider = d < firstDiagonal ? rook : bishop;
      var ray = 0;
      var own = -1;
      for (
        var i = rayStart[kingSquare * 8 + d];
        i < rayStart[kingSquare * 8 + d + 1];
        i++
      ) {
        final t = rays[i];
        final p = sq[t];
        if (own < 0) ray |= 1 << t;
        if (p == empty) continue;
        if (p & black == us) {
          if (own >= 0) break;
          own = t;
          continue;
        }
        final type = p & 7;
        if (type == slider || type == queen) {
          if (own < 0) {
            checkers++;
            checkMask |= ray;
          } else {
            _pinSquare[pins] = own;
            _pinDirection[pins++] = d;
          }
        }
        break;
      }
    }
    for (
      var i = _knightStart[kingSquare];
      i < _knightStart[kingSquare + 1];
      i++
    ) {
      final t = _knightTargets[i];
      if (sq[t] == them | knight) {
        checkers++;
        checkMask |= 1 << t;
      }
    }
    final kingFile = kingSquare & 7;
    final enemyPawn = them | pawn;
    // An enemy pawn attacks the king from one rank ahead of it (seen from the side to move).
    final ahead = us == 0 ? kingSquare + 8 : kingSquare - 8;
    if (ahead >= 0 && ahead < 64) {
      if (kingFile > 0 && sq[ahead - 1] == enemyPawn) {
        checkers++;
        checkMask |= 1 << (ahead - 1);
      }
      if (kingFile < 7 && sq[ahead + 1] == enemyPawn) {
        checkers++;
        checkMask |= 1 << (ahead + 1);
      }
    }
    if (checkers == 0) checkMask = -1;

    // King moves, with the king taken off the board so that it can't hide behind itself from
    // a slider.
    sq[kingSquare] = empty;
    for (var i = _kingStart[kingSquare]; i < _kingStart[kingSquare + 1]; i++) {
      final t = _kingTargets[i];
      final p = sq[t];
      if (p != empty && p & black == us) continue;
      if (!_attacked(t, them)) out[n++] = kingSquare | t << 6;
    }
    sq[kingSquare] = us | king;
    if (checkers > 1) return n;

    if (checkers == 0) n = _castlingMoves(out, n, us, them);

    final forward = us == 0 ? 8 : -8;
    final doubleRank = us == 0 ? 1 : 6;
    for (var s = 0; s < 64; s++) {
      final p = sq[s];
      if (p == empty || p & black != us) continue;
      final type = p & 7;
      if (type == king) continue;
      var pin = -1;
      for (var j = 0; j < pins; j++) {
        if (_pinSquare[j] == s) pin = _pinDirection[j];
      }
      final mask = pin < 0 ? checkMask : checkMask & _line(kingSquare, pin);

      if (type == pawn) {
        final file = s & 7;
        final one = s + forward;
        if (sq[one] == empty) {
          if ((mask >> one) & 1 != 0) n = _pawnMove(out, n, s, one);
          final two = one + forward;
          if (s >> 3 == doubleRank &&
              sq[two] == empty &&
              (mask >> two) & 1 != 0) {
            out[n++] = s | two << 6 | doubleStepFlag;
          }
        }
        if (file > 0) n = _pawnCapture(out, n, s, one - 1, mask, kingSquare);
        if (file < 7) n = _pawnCapture(out, n, s, one + 1, mask, kingSquare);
      } else if (type == knight) {
        if (pin >= 0) continue;
        for (var i = _knightStart[s]; i < _knightStart[s + 1]; i++) {
          final t = _knightTargets[i];
          final q = sq[t];
          if ((q == empty || q & black == them) && (mask >> t) & 1 != 0) {
            out[n++] = s | t << 6;
          }
        }
      } else {
        final first = type == bishop ? firstDiagonal : 0;
        final last = type == rook ? firstDiagonal : 8;
        for (var d = first; d < last; d++) {
          for (var i = rayStart[s * 8 + d]; i < rayStart[s * 8 + d + 1]; i++) {
            final t = rays[i];
            final q = sq[t];
            if (q != empty && q & black == us) break;
            if ((mask >> t) & 1 != 0) out[n++] = s | t << 6;
            if (q != empty) break;
          }
        }
      }
    }
    return n;
  }

  /// The squares on the line through [kingSquare] in direction [d] (both ways): where a piece
  /// pinned along it may still go.
  int _line(int kingSquare, int d) {
    var line = 0;
    final forward = kingSquare * 8 + d;
    final back = kingSquare * 8 + (d ^ 1);
    for (var i = _rayStart[forward]; i < _rayStart[forward + 1]; i++) {
      line |= 1 << _raySquares[i];
    }
    for (var i = _rayStart[back]; i < _rayStart[back + 1]; i++) {
      line |= 1 << _raySquares[i];
    }
    return line;
  }

  /// The pawn on [from] taking on [to], diagonally ahead: a capture that [mask] allows, or
  /// en passant.
  int _pawnCapture(
    Int32List out,
    int n,
    int from,
    int to,
    int mask,
    int kingSquare,
  ) {
    final q = squares[to];
    if (q != empty && q & black != _side) {
      if ((mask >> to) & 1 != 0) return _pawnMove(out, n, from, to);
    } else if (to == _enPassant && _enPassantIsLegal(from, to, kingSquare)) {
      out[n++] = from | to << 6 | enPassantFlag;
    }
    return n;
  }

  /// A pawn's move from [from] to [to], as the four promotions when it reaches the last rank.
  int _pawnMove(Int32List out, int n, int from, int to) {
    final move = from | to << 6;
    if (to >> 3 != 0 && to >> 3 != 7) {
      out[n] = move;
      return n + 1;
    }
    for (var promotion = 4; promotion >= 1; promotion--) {
      out[n++] = move | promotion << 12;
    }
    return n;
  }

  /// Castling for [us], not in check: the right, empty squares between, and neither the
  /// square the king passes nor the one it lands on attacked.
  int _castlingMoves(Int32List out, int start, int us, int them) {
    final sq = squares;
    final home = us == 0 ? 4 : 60;
    final rights = us == 0 ? _castling : _castling >> 2;
    var n = start;
    if (rights & whiteKingSide != 0 &&
        sq[home + 1] == empty &&
        sq[home + 2] == empty &&
        !_attacked(home + 1, them) &&
        !_attacked(home + 2, them)) {
      out[n++] = home | (home + 2) << 6 | castlingFlag;
    }
    if (rights & whiteQueenSide != 0 &&
        sq[home - 1] == empty &&
        sq[home - 2] == empty &&
        sq[home - 3] == empty &&
        !_attacked(home - 1, them) &&
        !_attacked(home - 2, them)) {
      out[n++] = home | (home - 2) << 6 | castlingFlag;
    }
    return n;
  }

  /// Whether the pawn on [from] may take en passant on [to]: tried on the board, because
  /// taking can open a line to the king that no pin test sees (both pawns leave one rank).
  bool _enPassantIsLegal(int from, int to, int kingSquare) {
    final sq = squares;
    final us = _side;
    final captured = to ^ 8;
    sq[from] = empty;
    sq[captured] = empty;
    sq[to] = us | pawn;
    final legal = !_attacked(kingSquare, us ^ black);
    sq[from] = us | pawn;
    sq[captured] = (us ^ black) | pawn;
    sq[to] = empty;
    return legal;
  }

  /// Whether a piece of colour [by] (0 or [black]) attacks [square].
  bool _attacked(int square, int by) {
    final sq = squares;
    final file = square & 7;
    final pawnPiece = by | pawn;
    // A pawn attacks from one rank behind the square, seen from its own side.
    final behind = by == 0 ? square - 8 : square + 8;
    if (behind >= 0 && behind < 64) {
      if (file > 0 && sq[behind - 1] == pawnPiece) return true;
      if (file < 7 && sq[behind + 1] == pawnPiece) return true;
    }
    final knightPiece = by | knight;
    for (var i = _knightStart[square]; i < _knightStart[square + 1]; i++) {
      if (sq[_knightTargets[i]] == knightPiece) return true;
    }
    final kingPiece = by | king;
    for (var i = _kingStart[square]; i < _kingStart[square + 1]; i++) {
      if (sq[_kingTargets[i]] == kingPiece) return true;
    }
    final rays = _raySquares;
    final rayStart = _rayStart;
    final queenPiece = by | queen;
    for (var d = 0; d < 8; d++) {
      final slider = by | (d < firstDiagonal ? rook : bishop);
      for (
        var i = rayStart[square * 8 + d];
        i < rayStart[square * 8 + d + 1];
        i++
      ) {
        final p = sq[rays[i]];
        if (p == empty) continue;
        if (p == slider || p == queenPiece) return true;
        break;
      }
    }
    return false;
  }
}
