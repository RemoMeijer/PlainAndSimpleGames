import 'package:plainsimplegames_core/games/sudoku/grid.dart';
import 'package:test/test.dart';

// Frozen forever: saves store cells as `row * 9 + column` (sheet §3).
void main() {
  test(
    'cells are numbered row * 9 + column, boxes left to right, top to bottom',
    () {
      const expected = {
        0: (0, 0, 0),
        8: (0, 8, 2),
        9: (1, 0, 0),
        30: (3, 3, 4),
        40: (4, 4, 4),
        44: (4, 8, 5),
        60: (6, 6, 8),
        72: (8, 0, 6),
        80: (8, 8, 8),
      };
      for (final MapEntry(key: cell, value: (row, column, box))
          in expected.entries) {
        expect(
          (rowOf(cell), columnOf(cell), boxOf(cell)),
          (row, column, box),
          reason: 'cell $cell',
        );
      }
    },
  );

  test(
    'houses: 9 rows, then 9 columns, then 9 boxes, cells in increasing order',
    () {
      expect(houses, hasLength(27));
      expect(houses[0], [0, 1, 2, 3, 4, 5, 6, 7, 8]);
      expect(houses[9 + 4], [4, 13, 22, 31, 40, 49, 58, 67, 76]);
      expect(houses[18 + 4], [30, 31, 32, 39, 40, 41, 48, 49, 50]);
      for (var house = 0; house < 27; house++) {
        final cells = houses[house];
        expect(cells, hasLength(9));
        expect(cells, orderedEquals([...cells]..sort()));
        for (var cell = 0; cell < cellCount; cell++) {
          expect(
            inHouse(house, cell),
            cells.contains(cell),
            reason: 'house $house, cell $cell',
          );
        }
      }
      for (var cell = 0; cell < cellCount; cell++) {
        expect(
          houses.where((h) => h.contains(cell)),
          hasLength(3),
          reason: 'cell $cell',
        );
      }
    },
  );

  test(
    'peers: the 20 other cells of the row, column and box, in increasing order',
    () {
      for (var cell = 0; cell < cellCount; cell++) {
        final expected = {
          for (final house in houses)
            if (house.contains(cell)) ...house,
        }..remove(cell);
        expect(
          peers[cell],
          orderedEquals(expected.toList()..sort()),
          reason: 'cell $cell',
        );
        for (var other = 0; other < cellCount; other++) {
          expect(
            sees(cell, other),
            expected.contains(other),
            reason: '$cell sees $other',
          );
        }
      }
    },
  );

  test('the tables are read-only', () {
    expect(() => houses[0][0] = 1, throwsUnsupportedError);
    expect(() => peers[0][0] = 1, throwsUnsupportedError);
    expect(() => houses.add(houses[0]), throwsUnsupportedError);
  });
}
