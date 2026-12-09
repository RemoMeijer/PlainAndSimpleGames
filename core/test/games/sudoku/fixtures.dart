import 'dart:typed_data';

import 'package:plainsimplegames_core/games/sudoku/bank.dart';
import 'package:plainsimplegames_core/games/sudoku/deal.dart';
import 'package:plainsimplegames_core/games/sudoku/exact_solver.dart';
import 'package:plainsimplegames_core/games/sudoku/move.dart';
import 'package:plainsimplegames_core/games/sudoku/options.dart';
import 'package:plainsimplegames_core/games/sudoku/rules.dart';
import 'package:plainsimplegames_core/games/sudoku/state.dart';
import 'package:test/test.dart';

const rules = SudokuRules();
const easy = SudokuOptions(level: BankLevel.easy);

/// An Easy puzzle (the won golden's deal) and its one solution, for hand-made positions.
const puzzle =
    '090080000000500138200000709070809004609403072000005090024350061000001240915240080';
final Uint8List solution = solveExact(SudokuDeal.decode(puzzle).puzzle)
    .solution!;

/// The start state of [puzzle].
final SudokuState fresh = rules.start(easy, SudokuDeal.decode(puzzle));

/// The empty cells of [puzzle], in cell order.
final List<int> empties = [
  for (var c = 0; c < 81; c++)
    if (fresh.cells[c] == 0) c,
];

/// A number other than [solution]'s in [cell] (an empty cell of [puzzle]): it clashes once
/// the board is otherwise full.
int wrong(int cell) => solution[cell] % 9 + 1;

/// Plays [m] after checking it is legal, and checks that [s] is left exactly as it was.
SudokuState play(SudokuState s, SudokuMove m) {
  expect(rules.isLegal(s, m), isTrue, reason: 'move ${m.code} is legal');
  final before = [List.of(s.given), List.of(s.cells), List.of(s.notes)];
  final after = rules.apply(s, m);
  expect([s.given, s.cells, s.notes], before, reason: 'apply left s unchanged');
  return after;
}

/// Plays [moves] in order with [play].
SudokuState playAll(SudokuState s, List<SudokuMove> moves) =>
    moves.fold(s, play);

/// Every empty cell of [puzzle] filled with [solution], except that [except] gets [number].
List<SudokuMove> fill({int except = -1, int number = 0}) => [
  for (final c in empties)
    SudokuMove.put(c, c == except ? number : solution[c]),
];

SudokuMove cast(int code) => code as SudokuMove;

SudokuMove put(int cell, int n) => SudokuMove.put(cell, n);
SudokuMove erase(int cell) => SudokuMove.erase(cell);
SudokuMove noteOn(int cell, int n) => SudokuMove.note(cell, n, on: true);
SudokuMove noteOff(int cell, int n) => SudokuMove.note(cell, n, on: false);
