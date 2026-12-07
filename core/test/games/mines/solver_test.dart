import 'dart:typed_data';

import 'package:plainsimplegames_core/engine/rng.dart';
import 'package:plainsimplegames_core/games/mines/solver.dart';
import 'package:test/test.dart';

/// A board as a player sees it: one string per row, `#` closed, a digit an open number.
Uint8List seen(List<String> rows) => Uint8List.fromList([
  for (final row in rows)
    for (final ch in row.split('')) ch == '#' ? 0 : 32 | int.parse(ch),
]);

List<List<int>> solve(List<String> rows, int mines, {int workLimit = 100000}) =>
    MinesSolver(
      rows.first.length,
      rows.length,
      mines,
      workLimit: workLimit,
    ).deduce(seen(rows)).pair;

List<int> neighbours(int w, int h, int i) => [
  for (var dy = -1; dy <= 1; dy++)
    for (var dx = -1; dx <= 1; dx++)
      if ((dx != 0 || dy != 0) &&
          i % w + dx >= 0 &&
          i % w + dx < w &&
          i ~/ w + dy >= 0 &&
          i ~/ w + dy < h)
        i + dy * w + dx,
];

/// Every arrangement of [mines] mines over the closed cells that fits the open numbers; returns
/// the closed cells that are safe in all of them and those that are mines in all of them.
({List<int> safe, List<int> mines}) bruteForce(
  int w,
  int h,
  int mines,
  Uint8List board,
) {
  final closed = [
    for (var i = 0; i < w * h; i++)
      if (board[i] & 32 == 0) i,
  ];
  final count = Uint8List(w * h);
  final mineIn = List.filled(closed.length, 0),
      safeIn = List.filled(closed.length, 0);
  final pick = List.filled(closed.length, false);
  var fits = 0;
  bool over(int cell) {
    for (final n in neighbours(w, h, cell)) {
      if (board[n] & 32 != 0 && count[n] > board[n] & 15) return true;
    }
    return false;
  }

  void go(int pos, int left) {
    if (closed.length - pos < left) return;
    if (pos == closed.length) {
      for (var i = 0; i < w * h; i++) {
        if (board[i] & 32 != 0 && count[i] != board[i] & 15) return;
      }
      fits++;
      for (var c = 0; c < closed.length; c++) {
        if (pick[c]) {
          mineIn[c]++;
        } else {
          safeIn[c]++;
        }
      }
      return;
    }
    go(pos + 1, left);
    if (left == 0) return;
    for (final n in neighbours(w, h, closed[pos])) {
      count[n]++;
    }
    pick[pos] = true;
    if (!over(closed[pos])) go(pos + 1, left - 1);
    pick[pos] = false;
    for (final n in neighbours(w, h, closed[pos])) {
      count[n]--;
    }
  }

  go(0, mines);
  expect(fits, greaterThan(0));
  return (
    safe: [
      for (var c = 0; c < closed.length; c++)
        if (mineIn[c] == 0) closed[c],
    ],
    mines: [
      for (var c = 0; c < closed.length; c++)
        if (safeIn[c] == 0) closed[c],
    ],
  );
}

extension on ({List<int> safe, List<int> mines}) {
  List<List<int>> get pair => [safe, mines];
}

/// The §3 layout with mines at [cells].
Uint8List layout(int cells, List<int> mines) {
  final out = Uint8List(cells);
  for (final m in mines) {
    out[m] = 16;
  }
  return out;
}

void main() {
  group('rule 1', () {
    test('a number whose closed neighbours are all its mines', () {
      expect(solve(['1#1'], 1, workLimit: 0), [
        <int>[],
        [1],
      ]);
    });

    test('a number with all its mines known: the rest is safe', () {
      expect(solve(['1#1#'], 1, workLimit: 0), [
        [3],
        [1],
      ]);
    });
  });

  test('rule 2: one number inside another', () {
    // 1 sees {0,1}, 2 sees {0,1,2}: cell 2 is a mine; then the right 1 frees cell 1.
    expect(solve(['###', '121'], 2, workLimit: 0), [
      [1],
      [0, 2],
    ]);
  });

  group('rule 3 with the total mine count', () {
    // Both 1s see the closed middle cell 4: either one mine in {1, 4} or mines on 0 and 2.
    const rows = ['###', '1#1'];

    test('decides the border when the count leaves one arrangement size', () {
      expect(solve(rows, 2), [
        [1, 4],
        [0, 2],
      ]);
      expect(solve(rows, 1), [
        [0, 2],
        <int>[],
      ]);
    });

    test('makes no deduction past its work limit', () {
      expect(solve(rows, 2, workLimit: 0), [<int>[], <int>[]]);
    });

    // Two pairs with one mine each; the bottom row sees no number.
    const pairs = ['##', '11', '11', '##', '##'];

    test('frees the cells no number sees when the border takes every mine', () {
      expect(solve(pairs, 2), [
        [8, 9],
        <int>[],
      ]);
    });

    test('marks them all mines when the rest must hold the remainder', () {
      expect(solve(pairs, 4), [
        <int>[],
        [8, 9],
      ]);
    });

    test('refuses real 50/50s', () {
      expect(solve(pairs, 3), [<int>[], <int>[]]);
      expect(solve(['##', '11'], 1), [<int>[], <int>[]]);
    });
  });

  test('ignores flags and mine bits', () {
    final board = seen(['###', '1#1'])
      ..[0] |= 64
      ..[4] |= 16;
    expect(MinesSolver(3, 2, 2).deduce(board).pair, [
      [1, 4],
      [0, 2],
    ]);
  });

  test(
    'finds exactly the certain cells, by brute force on small random boards',
    () {
      final rng = Rng(108);
      var checked = 0, found = 0;
      for (var round = 0; round < 400; round++) {
        final w = 3 + rng.nextInt(3), h = 3 + rng.nextInt(3), n = w * h;
        final mines = 1 + rng.nextInt(n ~/ 4);
        final cells = List.generate(n, (i) => i);
        rng.shuffle(cells);
        final truth = cells.take(mines).toList();
        final solver = MinesSolver(w, h, mines);
        final stuck = solver.clearFrom(layout(n, truth), cells[mines]);
        // Open a few more safe cells so positions are not only solver fixed points.
        final board = Uint8List.fromList(stuck.board);
        for (var extra = rng.nextInt(3); extra > 0; extra--) {
          final c = cells[mines + rng.nextInt(n - mines)];
          board[c] = 32 | neighbours(w, h, c).where(truth.contains).length;
        }
        final expected = bruteForce(w, h, mines, board);
        expect(
          solver.deduce(board).pair,
          expected.pair,
          reason: 'round $round',
        );
        checked++;
        found += expected.safe.length + expected.mines.length;
      }
      expect(checked, 400);
      expect(found, greaterThan(0));
    },
  );

  group('clearFrom', () {
    test('clears a board only rule 3 solves, and not past its work limit', () {
      // Found by search: start 7 shows a 3 next to five closed cells.
      final mines = layout(9, [5, 6, 8]);
      final result = MinesSolver(3, 3, 3).clearFrom(mines, 7);
      expect(result.cleared, isTrue);
      expect(result.unsolved, isEmpty);
      expect(
        MinesSolver(3, 3, 3, workLimit: 0).clearFrom(mines, 7).cleared,
        isFalse,
      );
    });

    test('reports the unsolved cells of a 50/50', () {
      final result = MinesSolver(2, 3, 1).clearFrom(layout(6, [4]), 0);
      expect(result.cleared, isFalse);
      expect(result.unsolved, [4, 5]);
      expect(result.board[2], 32 | 1);
      expect(result.board[4] & 32, 0);
    });

    test('refuses a layout with the wrong mine count', () {
      expect(
        () => MinesSolver(2, 3, 2).clearFrom(layout(6, [4]), 0),
        throwsArgumentError,
      );
    });

    test('never opens a mine on random Expert boards', () {
      final rng = Rng(7);
      var cleared = 0;
      for (var round = 0; round < 30; round++) {
        final cells = List.generate(480, (i) => i)..remove(0);
        for (final c in [1, 30, 31]) {
          cells.remove(c);
        }
        rng.shuffle(cells);
        final result = MinesSolver(
          30,
          16,
          99,
        ).clearFrom(layout(480, cells.take(99).toList()), 0);
        if (result.cleared) cleared++;
        expect(result.unsolved.length, result.cleared ? 0 : greaterThan(0));
      }
      expect(cleared, lessThan(30));
    });
  });
}
