/// FEN (Forsyth–Edwards Notation), the usual text form of a chess position: for perft
/// positions, tests and the tools that train the bot. Pure, like the rest of `core`.
library;

import 'board.dart';
import 'pieces.dart';

const _letters = ' PNBRQK  pnbrqk';
const _castlingLetters = 'KQkq';

/// The FEN of the start position.
const startFen = 'rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1';

/// The board described by [fen]: six fields, one king per side, no pawn on the first or last
/// rank, and the side not to move not in check. Throws [FormatException] for anything else.
///
/// Brought into the form the board keeps (docs/games/chess.md §3), so equal positions get
/// equal keys: a castling right without its king and rook at home is dropped, and so is an
/// en-passant square with no pawn of the side to move beside the pawn that passed it.
Board boardFromFen(String fen) {
  final fields = fen.trim().split(RegExp(r'\s+'));
  if (fields.length != 6) _refuse('six fields');
  final squares = List.filled(64, empty);
  final ranks = fields[0].split('/');
  if (ranks.length != 8) _refuse('eight ranks');
  for (final (i, row) in ranks.indexed) {
    final rank = 7 - i;
    var file = 0;
    for (final char in row.split('')) {
      final skip = int.tryParse(char);
      if (skip != null && skip >= 1 && skip <= 8) {
        file += skip;
      } else {
        final piece = _letters.indexOf(char);
        if (piece <= 0 || char == ' ' || file > 7) _refuse('the pieces');
        squares[rank * 8 + file++] = piece;
      }
    }
    if (file != 8) _refuse('eight files per rank');
  }
  for (final colour in const [0, black]) {
    if (squares.where((p) => p == colour | king).length != 1) {
      _refuse('one king per side');
    }
  }
  for (var file = 0; file < 8; file++) {
    if (squares[file] & 7 == pawn || squares[56 + file] & 7 == pawn) {
      _refuse('no pawn on the first or last rank');
    }
  }

  final whiteToMove = switch (fields[1]) {
    'w' => true,
    'b' => false,
    _ => _refuse('w or b to move'),
  };
  final castling = _castling(fields[2], squares);
  final enPassant = _enPassant(fields[3], squares, whiteToMove: whiteToMove);
  final quiet = int.tryParse(fields[4]);
  final fullmove = int.tryParse(fields[5]);
  if (quiet == null || quiet < 0 || quiet > 9999) _refuse('the halfmove clock');
  if (fullmove == null || fullmove < 1) _refuse('the move number');

  final board = Board(
    squares,
    whiteToMove: whiteToMove,
    castling: castling,
    enPassant: enPassant,
    quiet: quiet,
  );
  final waitingKing = squares.indexOf(whiteToMove ? black | king : king);
  if (board.isAttacked(waitingKing, byWhite: whiteToMove)) {
    _refuse('the side not to move not in check');
  }
  return board;
}

/// The FEN of [board]. The board keeps no move number, so the caller gives it.
String fenOf(Board board, {int fullmove = 1}) {
  final rows = <String>[];
  for (var rank = 7; rank >= 0; rank--) {
    final row = StringBuffer();
    var gap = 0;
    for (var file = 0; file < 8; file++) {
      final piece = board.squares[rank * 8 + file];
      if (piece == empty) {
        gap++;
        continue;
      }
      if (gap > 0) row.write(gap);
      gap = 0;
      row.write(_letters[piece]);
    }
    if (gap > 0) row.write(gap);
    rows.add('$row');
  }
  final castling = [
    for (var bit = 0; bit < 4; bit++)
      if (board.castling & 1 << bit != 0) _castlingLetters[bit],
  ].join();
  return [
    rows.join('/'),
    board.whiteToMove ? 'w' : 'b',
    castling.isEmpty ? '-' : castling,
    board.enPassant < 0 ? '-' : squareName(board.enPassant),
    board.quiet,
    fullmove,
  ].join(' ');
}

/// A square's name, such as `e4`.
String squareName(int square) =>
    '${'abcdefgh'[fileOf(square)]}${rankOf(square) + 1}';

/// The square named [name], such as `e4`, or -1.
int squareNamed(String name) {
  if (name.length != 2) return -1;
  final file = 'abcdefgh'.indexOf(name[0]);
  final rank = '12345678'.indexOf(name[1]);
  return file < 0 || rank < 0 ? -1 : rank * 8 + file;
}

/// The castling field's rights, each kept only when its king and rook are at home.
int _castling(String field, List<int> squares) {
  if (field == '-') return 0;
  var rights = 0;
  for (final char in field.split('')) {
    final bit = _castlingLetters.indexOf(char);
    if (bit < 0 || rights & 1 << bit != 0) _refuse('the castling rights');
    rights |= 1 << bit;
  }
  const homes = [(4, 7), (4, 0), (60, 63), (60, 56)];
  for (final (bit, (kingHome, rookHome)) in homes.indexed) {
    final colour = bit < 2 ? 0 : black;
    if (squares[kingHome] != colour | king ||
        squares[rookHome] != colour | rook) {
      rights &= ~(1 << bit);
    }
  }
  return rights;
}

/// The en-passant field's square, or -1. A square must lie behind a pawn of the side that just
/// moved, with the square it came from empty; it is kept only when a pawn of the side to move
/// stands beside that pawn.
int _enPassant(String field, List<int> squares, {required bool whiteToMove}) {
  if (field == '-') return -1;
  final square = squareNamed(field);
  if (square < 0) _refuse('the en-passant square');
  final mover = whiteToMove ? black : 0;
  final passed = whiteToMove ? square - 8 : square + 8;
  final origin = whiteToMove ? square + 8 : square - 8;
  if (rankOf(square) != (whiteToMove ? 5 : 2) ||
      squares[passed] != mover | pawn ||
      squares[square] != empty ||
      squares[origin] != empty) {
    _refuse('the en-passant square');
  }
  final file = fileOf(passed);
  final ours = (mover ^ black) | pawn;
  final beside =
      (file > 0 && squares[passed - 1] == ours) ||
      (file < 7 && squares[passed + 1] == ours);
  return beside ? square : -1;
}

Never _refuse(String what) =>
    throw FormatException('Not a FEN chess position: check $what');
