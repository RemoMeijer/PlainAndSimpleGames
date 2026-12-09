import 'package:plainsimplegames_core/engine/rng.dart';
import 'package:plainsimplegames_core/games/sudoku/bank.dart';
import 'package:plainsimplegames_core/games/sudoku/disguise.dart';
import 'package:plainsimplegames_core/games/sudoku/exact_solver.dart';
import 'package:plainsimplegames_core/games/sudoku/grader.dart';
import 'package:plainsimplegames_core/games/sudoku/grid.dart';
import 'package:test/test.dart';

void main() {
  test('rows, columns and boxes map onto rows, columns and boxes', () {
    for (var seed = 0; seed < 200; seed++) {
      final disguise = Disguise.draw(Rng(seed));
      expect(
        {for (var c = 0; c < cellCount; c++) disguise.cellOf(c)},
        hasLength(cellCount),
        reason: 'seed $seed: a permutation',
      );
      for (var h = 0; h < houses.length; h++) {
        final image = {for (final cell in houses[h]) disguise.cellOf(cell)};
        final target = [
          for (var o = 0; o < houses.length; o++)
            if (houses[o].toSet().containsAll(image)) o,
        ];
        expect(target, hasLength(1), reason: 'seed $seed house $h');
        // A row or column stays a line, a box stays a box.
        expect(target.single >= 18, h >= 18, reason: 'seed $seed house $h');
      }
      final numbers = [for (var n = 1; n <= 9; n++) disguise.numberOf(n)];
      expect(numbers.toSet(), {1, 2, 3, 4, 5, 6, 7, 8, 9});
      expect(disguise.numberOf(0), 0);
    }
  });

  test('the same seed gives the same disguise', () {
    final puzzle = bankPuzzle(BankLevel.hard, 7);
    expect(
      Disguise.draw(Rng(5)).apply(puzzle),
      Disguise.draw(Rng(5)).apply(puzzle),
    );
    expect(
      Disguise.draw(Rng(5)).apply(puzzle),
      isNot(Disguise.draw(Rng(6)).apply(puzzle)),
    );
  });

  test('draws in the sheet order: relabel, bands, rows, stacks, columns, transpose', () {
    for (var seed = 0; seed < 20; seed++) {
      final rng = Rng(seed);
      final relabel = [1, 2, 3, 4, 5, 6, 7, 8, 9];
      rng.shuffle(relabel);
      List<int> lines() {
        final bands = [0, 1, 2];
        rng.shuffle(bands);
        final result = <int>[];
        for (final band in bands) {
          final inside = [0, 1, 2];
          rng.shuffle(inside);
          result.addAll([for (final i in inside) band * 3 + i]);
        }
        return result;
      }

      final rows = lines();
      final columns = lines();
      final transpose = rng.nextInt(2) == 1;
      final disguise = Disguise.draw(Rng(seed));
      for (var n = 1; n <= 9; n++) {
        expect(disguise.numberOf(n), relabel[n - 1]);
      }
      for (var row = 0; row < 9; row++) {
        for (var column = 0; column < 9; column++) {
          final old = rows[row] * 9 + columns[column];
          final shown = transpose ? column * 9 + row : row * 9 + column;
          expect(disguise.cellOf(old), shown, reason: 'seed $seed');
        }
      }
    }
  });

  test('every bank puzzle under a random disguise keeps one solution and its level', () {
    for (final level in BankLevel.values) {
      final tier = Tier.values[level.index];
      for (var i = 0; i < bankSize; i++) {
        final disguised = Disguise.draw(Rng(i * 3 + level.index))
            .apply(bankPuzzle(level, i));
        expect(
          solveExact(disguised).count,
          SolutionCount.one,
          reason: '$level #$i',
        );
        expect(grade(disguised, limit: tier).tier, tier, reason: '$level #$i');
        if (tier != Tier.easy) {
          final below = Tier.values[tier.index - 1];
          expect(
            grade(disguised, limit: below).tier,
            isNull,
            reason: '$level #$i',
          );
        }
      }
    }
  });
}
