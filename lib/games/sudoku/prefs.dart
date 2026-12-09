import 'package:flutter/foundation.dart';
import 'package:plainsimplegames_core/games/sudoku/rules.dart';

import '../../session/settings.dart';

/// What a tap means on the Sudoku screen (docs/games/sudoku.md §7): a cell, then a number, or a
/// number, then cells. The names are stored in `settings.json`, so they stay as they are.
enum InputOrder { cellFirst, numberFirst }

/// Sudoku's screen preferences (docs/ARCHITECTURE.md §8): only the input order, which changes
/// what a tap means on screen and never what a move means, so it is in neither the options,
/// the save nor the stats keys (sheet §2).
@immutable
final class SudokuPrefs {
  const SudokuPrefs({this.input = InputOrder.cellFirst});

  /// Cell first the first time (sheet §7).
  final InputOrder input;
}

/// Reads and writes [SudokuPrefs] in `settings.json` as `{"input": "cellFirst"}`.
const sudokuPrefs = SudokuPrefsCodec();

final class SudokuPrefsCodec implements PrefsCodec<SudokuPrefs> {
  const SudokuPrefsCodec();

  @override
  String get gameId => const SudokuRules().id;

  @override
  SudokuPrefs get defaults => const SudokuPrefs();

  @override
  SudokuPrefs decode(Object? json) => SudokuPrefs(
    input: switch (json) {
      {'input': final String input} =>
        InputOrder.values.asNameMap()[input] ?? defaults.input,
      _ => defaults.input,
    },
  );

  @override
  Object? encode(SudokuPrefs prefs) => {'input': prefs.input.name};
}
