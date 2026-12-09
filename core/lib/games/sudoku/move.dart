import 'grid.dart';

/// What a move does (docs/games/sudoku.md §5). Each value's index is its code in bits 0–1, so
/// the order is stable forever.
enum SudokuMoveKind {
  /// Write a number in a cell, over whatever number was there.
  put,

  /// Empty a cell: its number and all its notes.
  erase,

  /// Add a pencil mark.
  noteOn,

  /// Remove a pencil mark.
  noteOff,
}

const _kindMask = 0x3;
const _cellShift = 2;
const _cellMask = 0x7F;
const _numberShift = 9;
const _numberMask = 0xF;

/// Every valid code is below 2^13: three fields that fill bits 0–12 (sheet §5).
const _codeLimit = 1 << 13;

/// A Sudoku move (sheet §5): an extension type over its code, which saves store.
///
/// The code is `kind | cell << 2 | number << 9`, with number 0 for an erase. The move states
/// its result (a tap on a set mark becomes [SudokuMoveKind.noteOff]), so no screen setting can
/// change what a saved move means. Any int can be cast to a move, so a move value may be
/// invalid: [isValid] says, and `isLegal` checks it first.
extension type const SudokuMove._(int code) {
  const SudokuMove.put(int cell, int number)
    : assert(cell >= 0 && cell < cellCount && number >= 1 && number <= 9),
      code = cell << _cellShift | number << _numberShift;

  const SudokuMove.erase(int cell)
    : assert(cell >= 0 && cell < cellCount),
      code = 1 | cell << _cellShift;

  /// Pencil mark [number] on ([on]) or off.
  const SudokuMove.note(int cell, int number, {required bool on})
    : assert(cell >= 0 && cell < cellCount && number >= 1 && number <= 9),
      code = (on ? 2 : 3) | cell << _cellShift | number << _numberShift;

  /// The move with [code], or null when [code] is not one (sheet §5). Never throws.
  static SudokuMove? decode(int code) =>
      _isValidCode(code) ? SudokuMove._(code) : null;

  /// Whether this is a move sheet §5 allows on some board. An invalid move is never legal.
  bool get isValid => _isValidCode(code);

  SudokuMoveKind get kind => SudokuMoveKind.values[code & _kindMask];

  int get cell => (code >> _cellShift) & _cellMask;

  /// The number written or the mark, 1–9; 0 for an erase.
  int get number => (code >> _numberShift) & _numberMask;
}

/// Sheet §5's codes that are never a move, so each move has exactly one code.
bool _isValidCode(int code) {
  if (code < 0 || code >= _codeLimit) return false;
  if ((code >> _cellShift) & _cellMask >= cellCount) return false;
  final number = (code >> _numberShift) & _numberMask;
  return code & _kindMask == 1 ? number == 0 : number >= 1 && number <= 9;
}
