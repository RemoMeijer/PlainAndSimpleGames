import 'grid.dart';

/// What a move does (docs/games/mines.md §5). Each value's index is its code in bits 0–1, so the
/// order is stable forever. Kind bits 3 are never a valid move.
enum MinesMoveKind {
  /// Open a closed, unflagged cell.
  reveal,

  /// Put a flag on a closed cell, or take it off.
  flag,

  /// Open the neighbours of an open number whose flags are all placed.
  chord,
}

const _kindMask = 0x3;
const _cellShift = 2;
const _cellMask = 0x7FF;
const _onBit = 1 << 13;
const _codeLimit = 1 << 14;

/// A Minesweeper move (sheet §5): an extension type over its code, which saves store.
///
/// The code is `kind | cell << 2 | on << 13`. Any int can be cast to a move, so a move value may
/// be invalid: [isValid] says, and `isLegal` checks it first.
extension type const MinesMove._(int code) {
  const MinesMove.reveal(int cell)
    : assert(cell >= 0 && cell < maxCells),
      code = cell << _cellShift;

  const MinesMove.flag(int cell, {required bool on})
    : assert(cell >= 0 && cell < maxCells),
      code = 1 | cell << _cellShift | (on ? _onBit : 0);

  const MinesMove.chord(int cell)
    : assert(cell >= 0 && cell < maxCells),
      code = 2 | cell << _cellShift;

  /// The move with [code], or null when [code] is not one (sheet §5). Never throws.
  static MinesMove? decode(int code) =>
      _isValidCode(code) ? MinesMove._(code) : null;

  /// Whether this is a move sheet §5 allows on some board. An invalid move is never legal.
  bool get isValid => _isValidCode(code);

  /// The move's kind. Throws a [RangeError] for kind bits 3; check [isValid] first.
  MinesMoveKind get kind => MinesMoveKind.values[code & _kindMask];

  int get cell => (code >> _cellShift) & _cellMask;

  /// For a [MinesMoveKind.flag]: put it on (true) or take it off (false).
  bool get on => code & _onBit != 0;
}

/// Sheet §5's codes that are never a move, so each move has exactly one code.
bool _isValidCode(int code) {
  if (code < 0 || code >= _codeLimit) return false;
  final kind = code & _kindMask;
  if (kind == 3) return false;
  if ((code >> _cellShift) & _cellMask >= maxCells) return false;
  return kind == 1 || code & _onBit == 0;
}
