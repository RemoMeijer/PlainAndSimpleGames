import 'package:plainsimplegames_core/engine/rng.dart';
import 'package:plainsimplegames_core/games/sudoku/bank.dart';
import 'package:plainsimplegames_core/games/sudoku/options.dart';

import '../../session/session_controller.dart';

/// How far the seeds walk before they start again at 0: the largest multiple of the bank's
/// size that is a uint32. The deal takes puzzle `seed % 500`, and 2^32 is not a multiple of 500,
/// so wrapping at 2^32 would bring a few puzzles back early at the seam.
const sudokuSeedCycle = seedCount - seedCount % bankSize;

/// The seed of a new Sudoku game (docs/games/sudoku.md §4.3): the [previous] game's + 1, so
/// all 500 puzzles of a level come once before any comes again; a random one the first time.
int sudokuNewSeed(SudokuOptions options, int? previous) =>
    (previous == null ? randomSeed() : previous + 1) % sudokuSeedCycle;
