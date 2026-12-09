import 'dart:typed_data';

import 'grid.dart';

/// A Sudoku position (docs/games/sudoku.md §3). Immutable: every list is an unmodifiable view,
/// and `apply` builds a new state around fresh copies of only the lists a move changes.
final class SudokuState {
  SudokuState({
    required Uint8List given,
    required Uint8List cells,
    required Uint16List notes,
  }) : assert(
         given.length == cellCount &&
             cells.length == cellCount &&
             notes.length == cellCount,
       ),
       given = given.asUnmodifiableView(),
       cells = cells.asUnmodifiableView(),
       notes = notes.asUnmodifiableView();

  /// 1 for a given, 0 otherwise, by cell. Fixed by the deal, so every state of a game shares
  /// one list.
  final Uint8List given;

  /// The number in each cell, 1–9, or 0 for empty; givens included.
  final Uint8List cells;

  /// Each cell's pencil marks: bit `n − 1` set = mark `n`. Only empty cells have any.
  final Uint16List notes;

  bool isGiven(int cell) => given[cell] != 0;

  /// Whether [cell] holds pencil mark [n] (1–9).
  bool hasNote(int cell, int n) => notes[cell] >> (n - 1) & 1 != 0;
}
