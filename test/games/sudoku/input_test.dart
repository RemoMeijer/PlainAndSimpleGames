import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:plainsimplegames/games/sudoku/deals.dart';
import 'package:plainsimplegames/games/sudoku/input.dart';
import 'package:plainsimplegames/games/sudoku/prefs.dart';
import 'package:plainsimplegames_core/engine/rng.dart';
import 'package:plainsimplegames_core/engine/rules.dart';
import 'package:plainsimplegames_core/games/sudoku/exact_solver.dart';
import 'package:plainsimplegames_core/games/sudoku/bank.dart';
import 'package:plainsimplegames_core/games/sudoku/move.dart';
import 'package:plainsimplegames_core/games/sudoku/options.dart';
import 'package:plainsimplegames_core/games/sudoku/rules.dart';
import 'package:plainsimplegames_core/games/sudoku/state.dart';

const _rules = SudokuRules();

/// Cell 0 a given 5, cell 1 the player's 3, cell 2 empty with mark 4, the rest empty.
SudokuState _state() {
  final cells = Uint8List(81)
    ..[0] = 5
    ..[1] = 3;
  final given = Uint8List(81)..[0] = 1;
  final notes = Uint16List(81)..[2] = 1 << 3;
  return SudokuState(given: given, cells: cells, notes: notes);
}

void main() {
  final state = _state();

  group('Cell first', () {
    const input = SudokuInput();

    test('a cell selects, the same cell again deselects', () {
      final tap = input.tapCell(state, 2);
      expect(tap.input.selected, 2);
      expect(tap.move, isNull);
      expect(tap.input.tapCell(state, 2).input.selected, isNull);
    });

    test('a key with no cell selected shakes that key', () {
      final tap = input.tapKey(state, 7);
      expect(tap.move, isNull);
      expect(tap.refused, (key: true, at: 7));
    });

    test('Pen writes, Pencil toggles the mark, Erase empties; the cell stays '
        'selected', () {
      final on = input.tapCell(state, 2).input;
      expect(on.tapKey(state, 7).move, const SudokuMove.put(2, 7));
      expect(on.tapKey(state, 7).input.selected, 2);
      final pencil = on.withPencil(true);
      expect(
        pencil.tapKey(state, 4).move,
        const SudokuMove.note(2, 4, on: false),
      );
      expect(
        pencil.tapKey(state, 6).move,
        const SudokuMove.note(2, 6, on: true),
      );
      expect(on.tapKey(state, eraseKey).move, const SudokuMove.erase(2));
    });

    test('illegal moves shake the cell: a given, the same number, a mark on a '
        'number', () {
      final given = input.tapCell(state, 0).input;
      expect(given.tapKey(state, 1).refused, (key: false, at: 0));
      expect(given.tapKey(state, eraseKey).refused, (key: false, at: 0));
      final placed = input.tapCell(state, 1).input;
      expect(placed.tapKey(state, 3).refused, (key: false, at: 1));
      expect(placed.withPencil(true).tapKey(state, 2).refused, (
        key: false,
        at: 1,
      ));
      // Writing over another number is a move.
      expect(placed.tapKey(state, 8).move, const SudokuMove.put(1, 8));
    });

    test('highlights the selected cell\'s number', () {
      expect(input.tapCell(state, 1).input.highlighted(state), 3);
      expect(input.tapCell(state, 2).input.highlighted(state), 0);
    });
  });

  group('Number first', () {
    const input = SudokuInput(order: InputOrder.numberFirst);

    test('a key picks, the same key again drops it', () {
      final picked = input.tapKey(state, 7).input;
      expect(picked.picked, 7);
      expect(picked.highlighted(state), 7);
      expect(picked.tapKey(state, 7).input.picked, isNull);
    });

    test('each cell tap then plays the picked key', () {
      final seven = input.tapKey(state, 7).input;
      expect(seven.tapCell(state, 2).move, const SudokuMove.put(2, 7));
      expect(seven.tapCell(state, 5).move, const SudokuMove.put(5, 7));
      expect(
        seven.withPencil(true).tapCell(state, 2).move,
        const SudokuMove.note(2, 7, on: true),
      );
      final erase = input.tapKey(state, eraseKey).input;
      expect(erase.tapCell(state, 1).move, const SudokuMove.erase(1));
      expect(erase.tapCell(state, 3).refused, (key: false, at: 3));
    });

    test('a given picks its number; a filled cell does while nothing is '
        'picked', () {
      final seven = input.tapKey(state, 7).input;
      final tap = seven.tapCell(state, 0);
      expect(tap.move, isNull);
      expect(tap.input.picked, 5);
      expect(input.tapCell(state, 1).input.picked, 3);
      // With a key picked, a filled cell of the player's is written over.
      expect(seven.tapCell(state, 1).move, const SudokuMove.put(1, 7));
    });

    test('an empty cell with nothing picked shakes; so does the picked number '
        'on itself', () {
      expect(input.tapCell(state, 2).refused, (key: false, at: 2));
      final three = input.tapKey(state, 3).input;
      expect(three.tapCell(state, 1).refused, (key: false, at: 1));
    });
  });

  test('switching the order clears the selection and the picked key', () {
    final selected = const SudokuInput().tapCell(state, 2).input;
    final number = selected.withOrder(InputOrder.numberFirst);
    expect((number.selected, number.picked), (null, null));
    final picked = number
        .tapKey(state, 4)
        .input
        .withOrder(InputOrder.cellFirst);
    expect((picked.selected, picked.picked), (null, null));
  });

  test('a won game takes no tap and refuses none', () {
    final deal = _rules.deal(_rules.defaultOptions, 0);
    var won = _rules.start(_rules.defaultOptions, deal);
    final solution = solveExact(won.cells).solution!;
    for (var c = 0; c < 81; c++) {
      if (!won.isGiven(c)) {
        won = _rules.apply(won, SudokuMove.put(c, solution[c]));
      }
    }
    expect(_rules.outcome(won), Outcome.won);
    final selected = const SudokuInput(selected: 4);
    for (final tap in [
      selected.tapKey(won, 3),
      selected.tapCell(won, 4),
      const SudokuInput().tapKey(won, 3),
    ]) {
      expect((tap.move, tap.refused), (null, null));
    }
  });

  group('seeds (sheet §4.3)', () {
    const options = SudokuOptions(level: BankLevel.easy);

    test('walk on by one from the previous game', () {
      expect(sudokuNewSeed(options, 41), 42);
    });

    test('wrap within the largest multiple of 500 below 2^32, so the cycle '
        'of puzzles has no seam', () {
      expect(sudokuSeedCycle % bankSize, 0);
      expect(sudokuSeedCycle, lessThanOrEqualTo(seedCount));
      expect(seedCount - sudokuSeedCycle, lessThan(bankSize));
      final last = sudokuSeedCycle - 1;
      expect(last % bankSize, bankSize - 1);
      final next = sudokuNewSeed(options, last);
      expect(next, 0);
      expect(next % bankSize, (last % bankSize + 1) % bankSize);
      // A seed from beyond the cycle (an older build's) comes back into it.
      expect(sudokuNewSeed(options, seedCount - 1), lessThan(sudokuSeedCycle));
    });

    test('start somewhere random within the cycle the first time', () {
      for (var i = 0; i < 50; i++) {
        final seed = sudokuNewSeed(options, null);
        expect(seed, inInclusiveRange(0, sudokuSeedCycle - 1));
      }
    });
  });

  group('the input order preference', () {
    test('reads and writes its JSON; anything else is the default', () {
      const codec = sudokuPrefs;
      expect(codec.gameId, 'sudoku');
      expect(codec.encode(const SudokuPrefs(input: InputOrder.numberFirst)), {
        'input': 'numberFirst',
      });
      expect(
        codec.decode({'input': 'numberFirst'}).input,
        InputOrder.numberFirst,
      );
      expect(codec.decode({'input': 'sideways'}).input, InputOrder.cellFirst);
      expect(codec.decode(null).input, InputOrder.cellFirst);
    });
  });
}
