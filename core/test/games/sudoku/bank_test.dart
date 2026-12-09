import 'dart:typed_data';

import 'package:plainsimplegames_core/games/sudoku/bank.dart';
import 'package:plainsimplegames_core/games/sudoku/exact_solver.dart';
import 'package:plainsimplegames_core/games/sudoku/grader.dart';
import 'package:plainsimplegames_core/games/sudoku/grid.dart';
import 'package:test/test.dart';

const _tiers = {
  BankLevel.easy: Tier.easy,
  BankLevel.medium: Tier.medium,
  BankLevel.hard: Tier.hard,
};

void main() {
  for (final level in BankLevel.values) {
    group('bank ${level.name}', () {
      final puzzles = bankPuzzles(level);
      final tier = _tiers[level]!;

      test('holds $bankSize puzzles and nothing left over', () {
        expect(puzzles, hasLength(bankSize));
        expect(bankPuzzle(level, 0), puzzles.first);
        expect(bankPuzzle(level, bankSize - 1), puzzles.last);
        expect(() => bankPuzzle(level, bankSize), throwsRangeError);
      });

      test('no numbers outside 0-9 and no two givens clash', () {
        for (final (i, puzzle) in puzzles.indexed) {
          for (var a = 0; a < cellCount; a++) {
            expect(puzzle[a], inInclusiveRange(0, 9), reason: '#$i');
            if (puzzle[a] == 0) continue;
            for (final b in peers[a]) {
              expect(puzzle[b], isNot(puzzle[a]), reason: '#$i cells $a $b');
            }
          }
        }
      });

      test('every puzzle has exactly one solution', () {
        for (final (i, puzzle) in puzzles.indexed) {
          expect(solveExact(puzzle).count, SolutionCount.one, reason: '#$i');
        }
      });

      test('grades at its level and not at the one below', () {
        for (final (i, puzzle) in puzzles.indexed) {
          expect(grade(puzzle, limit: tier).tier, tier, reason: '#$i');
          if (tier != Tier.easy) {
            final below = Tier.values[tier.index - 1];
            expect(grade(puzzle, limit: below).tier, isNull, reason: '#$i');
          }
        }
      });

      test(
        'the grader reaches the exact solution and never removes its numbers',
        () {
          for (final (i, puzzle) in puzzles.indexed) {
            final solution = solveExact(puzzle).solution!;
            final graded = grade(puzzle, limit: tier, watch: solution);
            expect(graded.mistake, isNull, reason: '#$i');
            expect(graded.grid, solution, reason: '#$i');
          }
        },
      );

      test('givens: 36 in an Easy puzzle, and Medium and Hard are minimal', () {
        for (final (i, puzzle) in puzzles.indexed) {
          final givens = puzzle.where((n) => n != 0).length;
          if (level == BankLevel.easy) {
            expect(givens, 36, reason: '#$i');
            continue;
          }
          // Taking away any given must give the puzzle a second solution.
          for (var cell = 0; cell < cellCount; cell++) {
            if (puzzle[cell] == 0) continue;
            final fewer = Uint8List.fromList(puzzle)..[cell] = 0;
            expect(
              solveExact(fewer).count,
              SolutionCount.several,
              reason: '#$i cell $cell',
            );
          }
        }
      });

      test('no puzzle is in the bank twice', () {
        final seen = {for (final puzzle in puzzles) puzzle.join()};
        expect(seen, hasLength(bankSize));
      });
    });
  }

  test('no puzzle is in two levels', () {
    final all = [
      for (final level in BankLevel.values)
        for (final puzzle in bankPuzzles(level)) puzzle.join(),
    ];
    expect(all.toSet(), hasLength(all.length));
  });
}
