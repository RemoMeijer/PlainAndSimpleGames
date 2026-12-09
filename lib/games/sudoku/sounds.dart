import 'package:plainsimplegames_core/games/sudoku/events.dart';
import 'package:plainsimplegames_core/games/sudoku/move.dart';
import 'package:plainsimplegames_core/games/sudoku/state.dart';

import '../../platform/sound.dart';

/// The sounds of [move], played on [before] and giving [after] (docs/games/sudoku.md §6).
List<SoundEffect> moveSounds(
  SudokuState before,
  SudokuMove move,
  SudokuState after,
) => [for (final event in events(before, move, after)) eventSound(event)];

/// A number placed lands with `place`; erasing and pencil marks are `flip`; the win is `win`.
SoundEffect eventSound(SudokuEvent event) => switch (event.kind) {
  SudokuEventKind.placed => SoundEffect.place,
  SudokuEventKind.erased || SudokuEventKind.noted => SoundEffect.flip,
  SudokuEventKind.won => SoundEffect.win,
};
