import 'dart:typed_data';

import '../board.dart';
import '../geometry.dart';
import '../pieces.dart';
import 'levels.dart';
import 'seed.dart';
import 'weights.dart';

/// Material, always exact (docs/games/chess.md §8.5), by piece type: no level, taste or noise
/// ever changes it.
const pieceValues = [0, 100, 320, 330, 500, 900, 0, 0];

/// The features of the evaluation, each with a middlegame and an endgame weight in
/// `weights.dart`. The first 384 are the piece-square tables: feature `(type - 1) * 64 + s`
/// is a piece of that type on square `s` seen from its own side (a black piece on e7 counts as
/// a white one on e2).
const _pieceSquares = 0;
const _mobility =
    384; // + knight 0, bishop 1, rook 2, queen 3: per square it reaches
const _doubled = 388;
const _isolated = 389;
const _defendedPawn = 390;
const _passed = 391; // + 0 … 5: a passed pawn on its rank 2 … 7
const _bishopPair = 397;
const _rookOpen = 398;
const _rookHalfOpen = 399;
const _shield = 400;
const _kingOpenFile = 401;
const _kingZone =
    402; // + knight 0, bishop 1, rook 2, queen 3: per zone square attacked
const _tempo = 406;

/// The phase of a position, from 24 (every piece on the board) down to 0 (only kings and
/// pawns): knights and bishops count 1, rooks 2, queens 4.
const maxPhase = 24;
const _phaseOf = [0, 0, 1, 1, 2, 4, 0, 0];

/// The feature counts of a position (White's minus Black's) and its phase: what an offline
/// tuner needs to fit [evalWeights], since the evaluation is exactly
/// `material + (Σ mg[i]·counts[i] × phase + Σ eg[i]·counts[i] × (24 − phase)) ~/ 24`
/// from White's side, at full strength without taste or noise.
final class EvalTrace {
  EvalTrace._(this.counts, this.phase, this.material);

  /// One count per feature, [evalFeatureCount] of them.
  final Int32List counts;

  /// 0–[maxPhase].
  final int phase;

  /// The material balance in centipawns, White's minus Black's.
  final int material;
}

/// The feature counts of [board]'s position (see [EvalTrace]).
EvalTrace trace(Board board) {
  final counts = Int32List(evalFeatureCount);
  final e = Evaluator(botLevels.last, Taste.none, botIsWhite: true)
    .._trace = counts;
  e._collect(board);
  return EvalTrace._(counts, e._phase, e._material);
}

/// The evaluation of positions for one level and one game (sheet §8.5): exact material plus a
/// positional score from [evalWeights], scaled by the level and tilted by the game's taste.
///
/// One evaluator serves one search; it keeps its working arrays between calls so that
/// evaluating a position allocates nothing.
final class Evaluator {
  /// The evaluation for [level] with [taste], for a bot playing White when [botIsWhite]. Noise
  /// (levels 1–3) is rolled from [noiseSalt] and the position key.
  Evaluator(
    BotLevel level,
    Taste taste, {
    required bool botIsWhite,
    this._noiseSalt = 0,
  }) : _botSign = botIsWhite ? 1 : -1,
       _taste = taste,
       _noise = level.noise {
    for (var i = 0; i < evalFeatureCount; i++) {
      var scale = i < _mobility ? level.placement : level.judgement;
      if (i >= _mobility && i < _mobility + 4) {
        scale = scale * taste.mobility ~/ 100;
      } else if (i >= _shield && i < _tempo) {
        scale = scale * taste.kingSafety ~/ 100;
      }
      _mg[i] = evalWeights[i] * scale ~/ 100;
      _eg[i] = evalWeights[evalFeatureCount + i] * scale ~/ 100;
    }
  }

  final int _botSign;
  final Taste _taste;
  final int _noise;
  final int _noiseSalt;
  final _mg = Int32List(evalFeatureCount);
  final _eg = Int32List(evalFeatureCount);
  Int32List? _trace;

  // Per evaluation: the running middlegame and endgame sums, material and phase, and what
  // the pawn pass leaves for the pieces.
  int _mgSum = 0;
  int _egSum = 0;
  int _material = 0;
  int _phase = 0;
  int _pieces = 0;
  bool _canMate = true;
  final _pawnsOnFile = Int32List(16); // White's per file, then Black's
  final _highestPawn = Int32List(
    8,
  ); // per file, the highest rank of a black pawn, or -1
  final _lowestPawn = Int32List(
    8,
  ); // per file, the lowest rank of a white pawn, or 8
  int _whitePawnAttacks = 0;
  int _blackPawnAttacks = 0;
  int _whiteZone = 0;
  int _blackZone = 0;

  // The geometry tables as fields, as in `Board`: cheaper to read in the loops.
  final _knightStart = knightStart;
  final _knightTargets = knightTargets;
  final _rayStart = rayStart;
  final _raySquares = raySquares;

  /// The score of [board]'s position for the side to move, in centipawns.
  int evaluate(Board board) {
    _collect(board);
    var score =
        _material +
        (_mgSum * _phase + _egSum * (maxPhase - _phase)) ~/ maxPhase;
    if (_noise > 0) {
      final r = roll(_noiseSalt, board.key, 0) & 0xFFFF;
      score += (r * (2 * _noise + 1) >> 16) - _noise;
    }
    return board.whiteToMove ? score : -score;
  }

  void _add(int feature, int count) {
    _mgSum += _mg[feature] * count;
    _egSum += _eg[feature] * count;
    final trace = _trace;
    if (trace != null) trace[feature] += count;
  }

  /// Adds up every term of [board]'s position from White's side into the running sums.
  void _collect(Board board) {
    final sq = board.squares;
    _mgSum = 0;
    _egSum = 0;
    _material = 0;
    _phase = 0;
    _pieces = 0;
    _pawns(sq);
    if (!_canMate) {
      // Kings and at most one knight or bishop: a draw (sheet §6), whatever else it looks like.
      _mgSum = 0;
      _egSum = 0;
      return;
    }

    var whiteBishops = 0;
    var blackBishops = 0;
    var whiteQueenAway = false;
    var blackQueenAway = false;
    for (var s = 0; s < 64; s++) {
      final p = sq[s];
      if (p == empty) continue;
      final type = p & 7;
      final white = p < black;
      final sign = white ? 1 : -1;
      final own = white ? s : s ^ 56;
      _material += sign * pieceValues[type];
      _phase += _phaseOf[type];
      _add(_pieceSquares + (type - 1) * 64 + own, sign);
      switch (type) {
        case knight:
          _knight(sq, s, white, sign);
        case bishop:
          if (white) {
            whiteBishops++;
          } else {
            blackBishops++;
          }
          _slider(sq, s, white, sign, firstRay: 4, lastRay: 8, slot: 1);
        case rook:
          _slider(sq, s, white, sign, firstRay: 0, lastRay: 4, slot: 2);
          _rookFile(s, white, sign);
        case queen:
          _slider(sq, s, white, sign, firstRay: 0, lastRay: 8, slot: 3);
          if (own != 3) {
            if (white) {
              whiteQueenAway = true;
            } else {
              blackQueenAway = true;
            }
          }
        case king:
          _kingShelter(sq, s, white, sign);
      }
    }
    if (_phase > maxPhase) _phase = maxPhase;
    if (whiteBishops >= 2) _add(_bishopPair, 1);
    if (blackBishops >= 2) _add(_bishopPair, -1);
    _add(_tempo, board.whiteToMove ? 1 : -1);
    if (_trace == null) _addTaste(sq, whiteQueenAway, blackQueenAway);
  }

  /// The game's taste, from the bot's side only (`Taste`): not part of the trained weights.
  void _addTaste(Uint8List sq, bool whiteQueenAway, bool blackQueenAway) {
    final taste = _taste;
    final queenAway = _botSign > 0 ? whiteQueenAway : blackQueenAway;
    var mg = queenAway ? taste.earlyQueen : 0;
    if (taste.pawnPush != 0) {
      final ours = _botSign > 0 ? pawn : black | pawn;
      for (var s = 8; s < 56; s++) {
        if (sq[s] == ours) {
          mg += taste.pawnPush * (_botSign > 0 ? (s >> 3) - 1 : 6 - (s >> 3));
        }
      }
    }
    // Every piece but kings and pawns at the start: 14. Each one gone is a trade made.
    final traded = 14 - _pieces;
    _mgSum += _botSign * (mg + taste.trades * traded);
    _egSum += _botSign * taste.trades * traded;
  }

  /// The pawn pass: material, the pawn features, and what the pieces need later (pawn attacks,
  /// pawns per file, the king zones). Sets [_pieces] to the count of non-pawn, non-king pieces
  /// and [_canMate] to whether either side has more than a lone minor piece.
  void _pawns(Uint8List sq) {
    final onFile = _pawnsOnFile..fillRange(0, 16, 0);
    final highest = _highestPawn
      ..fillRange(0, 8, -1); // Black's highest rank per file
    final lowest = _lowestPawn
      ..fillRange(0, 8, 8); // White's lowest rank per file
    var whiteAttacks = 0;
    var blackAttacks = 0;
    var pieces = 0;
    var mating = false;
    for (var s = 0; s < 64; s++) {
      final p = sq[s];
      if (p == empty) continue;
      final type = p & 7;
      if (type == king) {
        if (p == king) {
          _whiteZone = _zone[s];
        } else {
          _blackZone = _zone[s];
        }
        continue;
      }
      if (type != pawn) {
        pieces++;
        if (type == rook || type == queen) mating = true;
        continue;
      }
      mating = true;
      final file = s & 7;
      final rank = s >> 3;
      if (p == pawn) {
        onFile[file]++;
        if (rank < lowest[file]) lowest[file] = rank;
        if (file > 0) whiteAttacks |= 1 << (s + 7);
        if (file < 7) whiteAttacks |= 1 << (s + 9);
      } else {
        onFile[8 + file]++;
        if (rank > highest[file]) highest[file] = rank;
        if (file > 0) blackAttacks |= 1 << (s - 9);
        if (file < 7) blackAttacks |= 1 << (s - 7);
      }
    }
    _pieces = pieces;
    _canMate = mating || pieces > 1;
    _whitePawnAttacks = whiteAttacks;
    _blackPawnAttacks = blackAttacks;

    for (var file = 0; file < 8; file++) {
      final w = onFile[file];
      final b = onFile[8 + file];
      if (w > 1) _add(_doubled, w - 1);
      if (b > 1) _add(_doubled, -(b - 1));
    }
    for (var s = 8; s < 56; s++) {
      final p = sq[s];
      if (p & 7 != pawn) continue;
      final file = s & 7;
      final rank = s >> 3;
      final white = p == pawn;
      final sign = white ? 1 : -1;
      final base = white ? 0 : 8;
      final left = file > 0 ? onFile[base + file - 1] : 0;
      final right = file < 7 ? onFile[base + file + 1] : 0;
      if (left == 0 && right == 0) _add(_isolated, sign);
      final defenders = white ? whiteAttacks : blackAttacks;
      if ((defenders >>> s) & 1 != 0) _add(_defendedPawn, sign);
      var passed = true;
      for (var f = file - 1; f <= file + 1; f++) {
        if (f < 0 || f > 7) continue;
        if (white ? highest[f] > rank : lowest[f] < rank) passed = false;
      }
      if (passed) _add(_passed + (white ? rank : 7 - rank) - 1, sign);
    }
  }

  void _knight(Uint8List sq, int s, bool white, int sign) {
    final enemyPawns = white ? _blackPawnAttacks : _whitePawnAttacks;
    final zone = white ? _blackZone : _whiteZone;
    final colour = white ? 0 : black;
    var reach = 0;
    var inZone = 0;
    for (var i = _knightStart[s]; i < _knightStart[s + 1]; i++) {
      final t = _knightTargets[i];
      if ((zone >>> t) & 1 != 0) inZone++;
      final q = sq[t];
      if (q != empty && q & black == colour) continue;
      if ((enemyPawns >>> t) & 1 == 0) reach++;
    }
    _add(_mobility, sign * reach);
    if (inZone > 0) _add(_kingZone, sign * inZone);
  }

  /// Mobility and king-zone attacks of a bishop, rook or queen on [s] along rays
  /// [firstRay] ..< [lastRay]; [slot] is its place among the four mobility features.
  void _slider(
    Uint8List sq,
    int s,
    bool white,
    int sign, {
    required int firstRay,
    required int lastRay,
    required int slot,
  }) {
    final enemyPawns = white ? _blackPawnAttacks : _whitePawnAttacks;
    final zone = white ? _blackZone : _whiteZone;
    final colour = white ? 0 : black;
    final rays = _raySquares;
    final start = _rayStart;
    var reach = 0;
    var inZone = 0;
    for (var d = firstRay; d < lastRay; d++) {
      for (var i = start[s * 8 + d]; i < start[s * 8 + d + 1]; i++) {
        final t = rays[i];
        if ((zone >>> t) & 1 != 0) inZone++;
        final q = sq[t];
        if (q != empty && q & black == colour) break;
        if ((enemyPawns >>> t) & 1 == 0) reach++;
        if (q != empty) break;
      }
    }
    _add(_mobility + slot, sign * reach);
    if (inZone > 0) _add(_kingZone + slot, sign * inZone);
  }

  void _rookFile(int s, bool white, int sign) {
    final file = s & 7;
    final ours = _pawnsOnFile[(white ? 0 : 8) + file];
    final theirs = _pawnsOnFile[(white ? 8 : 0) + file];
    if (ours != 0) return;
    _add(theirs == 0 ? _rookOpen : _rookHalfOpen, sign);
  }

  /// Pawns in front of the king (one and two ranks ahead, its file and the two beside it) and
  /// files beside it without a pawn of its own.
  void _kingShelter(Uint8List sq, int s, bool white, int sign) {
    final file = s & 7;
    final rank = s >> 3;
    final ownPawn = white ? pawn : black | pawn;
    final step = white ? 1 : -1;
    var shield = 0;
    var open = 0;
    for (var f = file - 1; f <= file + 1; f++) {
      if (f < 0 || f > 7) continue;
      for (var k = 1; k <= 2; k++) {
        final r = rank + step * k;
        if (r >= 0 && r < 8 && sq[r * 8 + f] == ownPawn) shield++;
      }
      if (_pawnsOnFile[(white ? 0 : 8) + f] == 0) open++;
    }
    if (shield > 0) _add(_shield, sign * shield);
    if (open > 0) _add(_kingOpenFile, sign * open);
  }
}

/// For each square, the king zone of a king standing there as a bit set: the square and the
/// ones next to it.
final List<int> _zone = [
  for (var s = 0; s < 64; s++)
    () {
      var zone = 1 << s;
      for (var i = kingStart[s]; i < kingStart[s + 1]; i++) {
        zone |= 1 << kingTargets[i];
      }
      return zone;
    }(),
];
