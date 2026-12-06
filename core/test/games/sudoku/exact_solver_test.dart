import 'package:plainsimplegames_core/games/sudoku/exact_solver.dart';
import 'package:test/test.dart';

// HoDoKu's XY-Wing example puzzle (hodoku.sourceforge.net, "xy01") and its solution.
const _puzzle =
    '....6........1.863..3..9...9.4......3.....7.457.82.........658.69...7.......4..3.';
const _solution =
    '857362941249715863163489275924673158386951724571824396432196587698537412715248639';

// HoDoKu's AIC example puzzle ("aic101"): it needs chains, beyond every tier of the grader.
const _rejected =
    '.......69.8..2.13..1......4..........4...9.7..671.29....1....8.3..........867.2.5';

void main() {
  test('a puzzle with one solution gives that solution', () {
    final result = solveExact(_cells(_puzzle));
    expect(result.count, SolutionCount.one);
    expect(result.solution!.join(), _solution);
    expect(_solves(result.solution!, _cells(_puzzle)), isTrue);
  });

  test('a full, valid grid is its own one solution', () {
    final result = solveExact(_cells(_solution));
    expect(result.count, SolutionCount.one);
    expect(result.solution!.join(), _solution);
  });

  test('a puzzle the grader rejects still has its one solution found', () {
    final result = solveExact(_cells(_rejected));
    expect(result.count, SolutionCount.one);
    expect(
      result.solution!.join(),
      '254317869986425137713896524139748652842569371567132948621954783375281496498673215',
    );
    expect(_solves(result.solution!, _cells(_rejected)), isTrue);
  });

  test('the empty grid stops at two solutions', () {
    final result = solveExact(List.filled(81, 0));
    expect(result.count, SolutionCount.several);
    expect(result.solution, isNull);
  });

  test('a solution with a 2/7 rectangle left open has two', () {
    // r4c2, r4c5, r6c2 and r6c5 hold 2 and 7 crosswise in two boxes: they can swap.
    final cells = _cells(_solution);
    for (final cell in [28, 31, 46, 49]) {
      cells[cell] = 0;
    }
    expect(solveExact(cells).count, SolutionCount.several);
  });

  test('clashing givens have no solution', () {
    final cells = _cells(_puzzle)..[0] = 6; // r1c5 is 6 already
    expect(solveExact(cells).count, SolutionCount.none);
    expect(solveExact(cells).solution, isNull);
  });

  test('givens that clash nowhere but leave no solution have none', () {
    // Row 1 holds 1–7; r4c1 and r7c2 hold 8, so r1c1 and r1c2 both need the 9.
    final cells = List.filled(81, 0);
    for (var column = 2; column < 9; column++) {
      cells[column] = column - 1;
    }
    cells[27] = 8;
    cells[55] = 8;
    expect(solveExact(cells).count, SolutionCount.none);
  });

  test('anything but 81 numbers 0–9 is an argument error', () {
    expect(() => solveExact(List.filled(80, 0)), throwsArgumentError);
    expect(() => solveExact(List.filled(81, 0)..[5] = 10), throwsArgumentError);
    expect(() => solveExact(List.filled(81, 0)..[5] = -1), throwsArgumentError);
  });
}

List<int> _cells(String text) => [
  for (final char in text.split('')) char == '.' ? 0 : int.parse(char),
];

/// Whether [grid] is a full grid with every row, column and box holding 1–9 once and every
/// given of [puzzle] in place; checked without the solver's own tables.
bool _solves(List<int> grid, List<int> puzzle) {
  for (var cell = 0; cell < 81; cell++) {
    if (puzzle[cell] != 0 && grid[cell] != puzzle[cell]) return false;
  }
  for (var i = 0; i < 9; i++) {
    final row = {for (var j = 0; j < 9; j++) grid[i * 9 + j]};
    final column = {for (var j = 0; j < 9; j++) grid[j * 9 + i]};
    final box = {
      for (var j = 0; j < 9; j++)
        grid[(i ~/ 3 * 3 + j ~/ 3) * 9 + i % 3 * 3 + j % 3],
    };
    for (final house in [row, column, box]) {
      if (house.length != 9 || house.contains(0)) return false;
    }
  }
  return true;
}
