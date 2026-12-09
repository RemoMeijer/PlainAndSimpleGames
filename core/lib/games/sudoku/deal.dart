import 'dart:typed_data';

import '../../engine/rng.dart';
import 'bank.dart';
import 'disguise.dart';
import 'grid.dart';

/// A Sudoku deal: the disguised puzzle, 81 numbers 0–9 row by row, 0 = empty
/// (docs/games/sudoku.md §4.3).
///
/// A class instead of a bare list, so every deal is a checked, unmodifiable puzzle whose givens
/// don't clash. Any such puzzle fits every level: `start` never refuses one.
final class SudokuDeal {
  SudokuDeal._(Uint8List puzzle) : puzzle = puzzle.asUnmodifiableView();

  /// Puzzle `seed % 500` of [level]'s bank list, disguised with `Rng(seed)` (§4.3). The next
  /// game's seed is this one + 1, so a level's 500 puzzles all come once before any comes back.
  factory SudokuDeal.dealt(BankLevel level, int seed) => SudokuDeal._(
    Disguise.draw(Rng(seed)).apply(bankPuzzle(level, seed % bankSize)),
  );

  /// Reads a deal from a save: exactly 81 characters `0`–`9` whose givens don't clash in a
  /// row, column or box (§4.3).
  ///
  /// Throws [FormatException] for anything else, and only that, because saves can be damaged
  /// or edited.
  factory SudokuDeal.decode(Object? json) {
    if (json is! String || json.length != cellCount) {
      throw const FormatException('A Sudoku deal is a string of 81 digits');
    }
    final puzzle = Uint8List(cellCount);
    for (var cell = 0; cell < cellCount; cell++) {
      final digit = json.codeUnitAt(cell) - 0x30;
      if (digit < 0 || digit > 9) {
        throw const FormatException('A Sudoku deal is a string of 81 digits');
      }
      puzzle[cell] = digit;
    }
    for (var cell = 0; cell < cellCount; cell++) {
      if (clashes(puzzle, cell)) {
        throw const FormatException('Two givens of a Sudoku deal clash');
      }
    }
    return SudokuDeal._(puzzle);
  }

  /// The 81 numbers, unmodifiable.
  final Uint8List puzzle;

  /// The saved form: the 81 numbers as digits, row by row.
  String encode() => String.fromCharCodes([for (final n in puzzle) 0x30 + n]);
}
