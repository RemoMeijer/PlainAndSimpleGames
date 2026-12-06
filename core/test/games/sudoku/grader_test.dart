import 'package:plainsimplegames_core/games/sudoku/candidate_grid.dart';
import 'package:plainsimplegames_core/games/sudoku/exact_solver.dart';
import 'package:plainsimplegames_core/games/sudoku/grader.dart';
import 'package:test/test.dart';

// The puzzles of HoDoKu's technique examples (hodoku.sourceforge.net/en/tech_*.php, "Original
// sudoku" on each example page), with the tier the grader gives them and the hardest technique
// its solve uses. Between them every technique takes part in a full grade.
const _graded = [
  (
    'fh01',
    '8....9..637..65....4.1.2..9.......4..54...61..6.......4..8.3.7....27..641..9....2',
    Tier.easy,
    Technique.nakedSingle,
  ),
  (
    'n102',
    '.1.9..74....8....3.7..2.69...4.3.2.....6.2.....8.1.3...81.7..3.3....8....69..3.2.',
    Tier.easy,
    Technique.hiddenSingle,
  ),
  (
    'lc101',
    '984.........5...4.........2..6.972....3..2..........1...5.6...34.7.5189..3...97..',
    Tier.medium,
    Technique.pointing,
  ),
  (
    'lc201',
    '.1....4.....6.3.....6.8...38..95.1...2.4...58795.........5..7.......7.......3.641',
    Tier.medium,
    Technique.claiming,
  ),
  (
    'n201',
    '7....9.3....1.5..64..26...9..2.83951..7........56.............31......6......4.1.',
    Tier.medium,
    Technique.nakedPair,
  ),
  (
    'n301',
    '.....4......17.6..48.3561....4..75......1.7..5...2..3495......612......8.........',
    Tier.medium,
    Technique.nakedTriple,
  ),
  (
    'h201',
    '....32..............76..914.96...8....5..8....3..4...5.5.2.....7.....56.9.4.1....',
    Tier.medium,
    Technique.hiddenPair,
  ),
  (
    'h301',
    '2.....4..5.......6..1.34.8....5...4...........6.79.....9.2..6....3..9..1....8..37',
    Tier.medium,
    Technique.hiddenTriple,
  ),
  (
    'n401',
    '.......6.....3..47.325.....6....7..52.7.1.9.8.81..4........2...........1..587....',
    Tier.hard,
    Technique.nakedQuad,
  ),
  (
    'h401',
    '8..57.29.39..........2.......1...5.8...496......8.....2.9.....1..8....7.56.....82',
    Tier.hard,
    Technique.hiddenQuad,
  ),
  (
    'bf201',
    '.........76...3..2..264...94.39...7......49.3..5....2..1.56....37..9..41.......6.',
    Tier.hard,
    Technique.xWing,
  ),
  (
    'bf301',
    '16.54..7...8..1.3..3.8.....7...5..696..9.2.57.............3..4........16...1645..',
    Tier.hard,
    Technique.swordfish,
  ),
  (
    'xy01',
    '....6........1.863..3..9...9.4......3.....7.457.82.........658.69...7.......4..3.',
    Tier.hard,
    Technique.yWing,
  ),
  (
    'xyz01',
    '.69..........21......8..4....153..8...76...5.......1..........39.2.8..1....34.2.5',
    Tier.hard,
    Technique.xyzWing,
  ),
  (
    'w02',
    '6......7.....2.....58..1.....4.....2...1..9.6597.4...892.4..6.....5.......68.3...',
    Tier.hard,
    Technique.wWing,
  ),
  (
    'sc01',
    '21..........9....4...4.7.......7..32...6......48.21..642...986...91.8...1.6.....9',
    Tier.hard,
    Technique.simpleColouring,
  ),
];

// Puzzles with one solution that need more than the Hard tier: HoDoKu's examples for an
// alternating inference chain and a death blossom. The second gets stuck after Hard steps.
const _rejected = [
  (
    'aic101',
    '.......69.8..2.13..1......4..........4...9.7..671.29....1....8.3..........867.2.5',
  ),
  (
    'db01',
    '.........2.....3495...3926..9.........41...8....598..4..182...6......7....3..6...',
  ),
];

void main() {
  group('graded puzzles', () {
    for (final (source, text, tier, hardest) in _graded) {
      test('HoDoKu $source is ${tier.name}, up to ${hardest.name}', () {
        final puzzle = _cells(text);
        final solution = solveExact(puzzle).solution!;
        final result = grade(puzzle, watch: solution);
        expect(result.tier, tier);
        expect(result.uses.keys.last, hardest);
        expect(result.grid, solution);
        expect(result.mistake, isNull);
      });

      // The sheet's definition: solved by the run limited to its tier, not by the one below.
      test('HoDoKu $source by runs limited to a tier', () {
        final puzzle = _cells(text);
        final full = grade(puzzle);
        for (final limit in Tier.values) {
          final limited = grade(puzzle, limit: limit);
          if (limit.index >= tier.index) {
            expect(limited.tier, tier, reason: 'limit ${limit.name}');
            expect(limited.grid, full.grid, reason: 'limit ${limit.name}');
          } else {
            expect(limited.tier, isNull, reason: 'limit ${limit.name}');
            expect(limited.grid, contains(0), reason: 'limit ${limit.name}');
          }
        }
      });
    }
  });

  group('rejected puzzles', () {
    for (final (source, text) in _rejected) {
      test('HoDoKu $source gets stuck, without a wrong step', () {
        final puzzle = _cells(text);
        final solution = solveExact(puzzle).solution!;
        final result = grade(puzzle, watch: solution);
        expect(result.tier, isNull);
        expect(result.mistake, isNull);
        expect(result.grid, contains(0));
        for (var cell = 0; cell < 81; cell++) {
          if (result.grid[cell] != 0) expect(result.grid[cell], solution[cell]);
        }
      });
    }

    test('a puzzle with two solutions gets stuck', () {
      // xy01's solution with a 2/7 rectangle in r4c2, r4c5, r6c2, r6c5 left open.
      final puzzle = _cells(
        '857362941249715863163489275924673158386951724571824396432196587698537412715248639',
      );
      for (final cell in [28, 31, 46, 49]) {
        puzzle[cell] = 0;
      }
      expect(grade(puzzle).tier, isNull);
    });

    test('clashing givens are rejected at once', () {
      final puzzle = _cells(_graded.first.$2)..[1] = 8; // r1c1 holds 8
      final result = grade(puzzle);
      expect(result.tier, isNull);
      expect(result.grid, puzzle);
      expect(result.uses, isEmpty);
    });
  });

  group('the watch', () {
    test('catches the first step that removes the watched number', () {
      final puzzle = _cells(_graded.first.$2);
      // The true solution with r1c2 and r1c3, both empty in the puzzle, swapped: some step
      // must take one of the two watched numbers out of its cell.
      const a = 1, b = 2;
      final solution = solveExact(puzzle).solution!;
      final watch = solution.toList()
        ..[a] = solution[b]
        ..[b] = solution[a];
      final result = grade(puzzle, watch: watch);
      expect(result.tier, isNull);
      final mistake = result.mistake!;
      expect([a, b], contains(mistake.cell));
      expect(mistake.number, watch[mistake.cell]);
      expect(mistake.technique.tier, Tier.easy);
    });

    test('a watch that is not a full grid is an argument error', () {
      final puzzle = _cells(_graded.first.$2);
      expect(() => grade(puzzle, watch: puzzle), throwsArgumentError);
      expect(
        () => grade(puzzle, watch: List.filled(80, 1)),
        throwsArgumentError,
      );
    });

    test('a watch that disagrees with the givens is an argument error', () {
      final puzzle = _cells(_graded.first.$2);
      final watch = solveExact(puzzle).solution!.toList()..[0] = 1;
      expect(() => grade(puzzle, watch: watch), throwsArgumentError);
    });

    test('sees removals and placements on the candidate grid', () {
      // xy01's solution: r1c1 is 8, r3c4 is 4, r4c4 is 6.
      final watch = _cells(
        '857362941249715863163489275924673158386951724571824396432196587698537412715248639',
      );
      final grid = CandidateGrid.position(
        List.filled(81, 0),
        List.filled(81, CandidateGrid.allCandidates),
        watch: watch,
      );
      expect(grid.remove(0, _mask([1, 2])), isTrue);
      expect(grid.remove(0, _mask([1, 2])), isFalse);
      grid.place(21, 4);
      expect(grid.mistake, isNull, reason: 'right numbers come and go freely');
      grid.place(30, 7);
      expect(grid.mistake, (cell: 30, number: 6));
      grid.remove(0, _mask([8]));
      expect(grid.mistake, (
        cell: 30,
        number: 6,
      ), reason: 'the first one stays');
    });
  });

  test('anything but 81 numbers 0–9 is an argument error', () {
    expect(() => grade(List.filled(80, 0)), throwsArgumentError);
    expect(() => grade(List.filled(81, 0)..[3] = 10), throwsArgumentError);
    expect(() => grade(List.filled(81, 0)..[3] = -1), throwsArgumentError);
  });

  test('the candidate grid starts from the givens', () {
    final grid = CandidateGrid.fromPuzzle(_cells(_graded.first.$2))!;
    // r1c2: row 1 holds 8, 9, 6; column 2 holds 7, 4, 5, 6; box 1 holds 8, 3, 7, 4.
    expect(grid.candidates[1], _mask([1, 2]));
    expect(grid.candidates[0], 0);
    expect(grid.numbers[0], 8);
    expect(grid.solved, isFalse);
  });

  test('techniques come in tier order, so a limit cuts the list', () {
    final tiers = Technique.values.map((t) => t.tier.index).toList();
    expect(tiers, orderedEquals([...tiers]..sort()));
  });
}

List<int> _cells(String text) => [
  for (final char in text.split('')) char == '.' ? 0 : int.parse(char),
];

int _mask(List<int> numbers) =>
    numbers.fold(0, (mask, n) => mask | 1 << (n - 1));
