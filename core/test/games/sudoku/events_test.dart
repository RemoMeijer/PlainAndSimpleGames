import 'package:plainsimplegames_core/games/sudoku/events.dart';
import 'package:plainsimplegames_core/games/sudoku/move.dart';
import 'package:plainsimplegames_core/games/sudoku/state.dart';
import 'package:test/test.dart';

import 'fixtures.dart';

List<SudokuEvent> _events(SudokuState before, SudokuMove m) =>
    events(before, m, play(before, m));

void main() {
  final a = empties.first;

  test('one event per move kind', () {
    expect(_events(fresh, put(a, 4)), [const SudokuEvent.placed(0, 4)]);
    final filled = play(fresh, put(a, 4));
    expect(_events(filled, erase(a)), [const SudokuEvent.erased(0)]);
    expect(_events(fresh, noteOn(a, 7)), [
      const SudokuEvent.noted(0, 7, on: true),
    ]);
    expect(_events(play(fresh, noteOn(a, 7)), noteOff(a, 7)), [
      const SudokuEvent.noted(0, 7, on: false),
    ]);
  });

  test('the last number wins; a clash on a full board does not', () {
    final moves = fill();
    final almost = playAll(fresh, moves.sublist(0, moves.length - 1));
    final last = empties.last;
    expect(_events(almost, moves.last), [
      SudokuEvent.placed(last, solution[last]),
      const SudokuEvent.won(),
    ]);
    expect(_events(almost, put(last, wrong(last))), [
      SudokuEvent.placed(last, wrong(last)),
    ]);
  });
}
