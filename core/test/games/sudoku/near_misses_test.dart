import 'package:plainsimplegames_core/games/sudoku/candidate_grid.dart';
import 'package:plainsimplegames_core/games/sudoku/colouring.dart';
import 'package:plainsimplegames_core/games/sudoku/fish.dart';
import 'package:plainsimplegames_core/games/sudoku/grid.dart';
import 'package:plainsimplegames_core/games/sudoku/intersections.dart';
import 'package:plainsimplegames_core/games/sudoku/singles.dart';
import 'package:plainsimplegames_core/games/sudoku/subsets.dart';
import 'package:test/test.dart';

// Near misses for the techniques whose published examples (techniques_test.dart) hold more than
// one instance, so no one-cell edit of them makes the technique find nothing. Each case is a
// small hand-built position, listing only the candidates that matter (every other cell is empty
// with no candidates), in two versions one change apart: the pattern complete, where the
// technique removes exactly the stated candidates, and the pattern broken by that one change,
// where it returns false and leaves the grid as it was.
//
// A position is written as cells with their candidates, `'r1c1': '12'` for a cell that can be a
// 1 or a 2 (row, column, from 1).

void main() {
  group('hidden single', () {
    // 5 in a 2x2 block of box 1: no row, column or box has one place left.
    const block = 'r1c1 r1c2 r2c1 r2c2';

    test('applies when one place is gone', () {
      // Without r2c2, row 2 has r2c1 alone (and column 2 has r1c2 alone): the first house in
      // scan order is row 2, so r2c1 gets the 5, which then clears its peers.
      final r = _run(_only(5, 'r1c1 r1c2 r2c1'), hiddenSingle);
      expect(r.found, isTrue);
      expect(r.changes, ['r2c1=5', 'r1c1<>5', 'r1c2<>5']);
    });

    test('finds nothing with the block complete', () {
      final r = _run(_only(5, block), hiddenSingle);
      expect(r.found, isFalse);
      expect(r.changes, isEmpty);
    });
  });

  group('pointing', () {
    // 5 in box 1 only in r1c1 and r1c2, so row 1 outside the box loses it.
    const box = 'r1c1 r1c2';
    const rest = 'r1c5 r1c8';

    test('applies when the box holds the 5 in one row only', () {
      final r = _run(_only(5, '$box $rest'), pointing);
      expect(r.found, isTrue);
      expect(r.changes, ['r1c5<>5', 'r1c8<>5']);
    });

    test('finds nothing with a third place in the box off that row', () {
      // r2c3 is in box 1 but not in row 1: the box's places no longer share a line.
      // (Boxes with a single place never point: a base needs two places or more.)
      final r = _run(_only(5, '$box r2c3 $rest'), pointing);
      expect(r.found, isFalse);
      expect(r.changes, isEmpty);
    });
  });

  group('claiming', () {
    // 5 in row 1 only in r1c1 and r1c2, both in box 1, so the rest of box 1 loses it.
    const row = 'r1c1 r1c2';

    test('applies when the row holds the 5 in one box only', () {
      final r = _run(_only(5, '$row r2c3'), claiming);
      expect(r.found, isTrue);
      expect(r.changes, ['r2c3<>5']);
    });

    test('finds nothing with a third place in the row outside the box', () {
      // r1c5 is in row 1 but in box 2: the row's places no longer share a box.
      final r = _run(_only(5, '$row r1c5 r2c3'), claiming);
      expect(r.found, isFalse);
      expect(r.changes, isEmpty);
    });
  });

  group('naked pair', () {
    // r1c1 and r1c2 hold only 1 and 2, so the rest of row 1 loses them.
    final pair = {'r1c1': '12', 'r1c2': '12', 'r1c5': '123', 'r1c6': '23'};

    test('applies when two cells share two candidates', () {
      final r = _run(pair, nakedPair);
      expect(r.found, isTrue);
      expect(r.changes, ['r1c5<>1', 'r1c5<>2', 'r1c6<>2']);
    });

    test('finds nothing when one of them has a third candidate', () {
      // r1c2 can also be a 4: the two cells no longer hold just two numbers between them. The
      // only other cell with two candidates, r1c6, shares one of them, three numbers in all.
      final r = _run({...pair, 'r1c2': '124'}, nakedPair);
      expect(r.found, isFalse);
      expect(r.changes, isEmpty);
    });
  });

  group('swordfish', () {
    // 5 in rows 1-3 only in columns 1-3, a pair of columns per row, so columns 1-3 lose it in
    // every other row.
    const rows = 'r1c1 r1c2 r2c2 r2c3 r3c1 r3c3';
    const others = 'r5c1 r6c2 r8c3';

    test('applies when three rows use three columns', () {
      final r = _run(_only(5, '$rows $others'), swordfish);
      expect(r.found, isTrue);
      expect(r.changes, ['r5c1<>5', 'r6c2<>5', 'r8c3<>5']);
    });

    test('finds nothing when one row uses a fourth column', () {
      // r1c4 makes the three rows span four columns. The columns as base lines don't form a
      // swordfish either: columns 1-3 span rows 1-3 plus 5, 6, 8, and rows 5, 6 and 8 can't be
      // base lines, having one place each (a base line needs two or more).
      final r = _run(_only(5, '$rows r1c4 $others'), swordfish);
      expect(r.found, isFalse);
      expect(r.changes, isEmpty);
    });
  });

  group('simple colouring', () {
    // Colour trap. 5 links (houses with exactly two places) form A=r1c1 - B=r6c1 (column 1)
    // - C=r6c7 (row 6) - D=r2c7 (column 7): A and C one colour, B and D the other. r2c2 sees A
    // by box 1 and D by row 2, so it sees both colours and loses the 5. Third places keep
    // those two houses from being links: r3c3 in box 1 and r2c4 in row 2.
    const chain = 'r1c1 r6c1 r6c7 r2c7';
    const decoys = 'r3c3 r2c4';

    test('trap: a cell seeing both colours loses the number', () {
      final r = _run(_only(5, '$chain r2c2 $decoys'), simpleColouring);
      expect(r.found, isTrue);
      expect(r.changes, ['r2c2<>5']);
    });

    test('trap near miss: a third place in column 7 breaks a link', () {
      // r9c7 joins C and D in column 7, so D is out of the cluster; r2c2 sees only A's colour.
      final r = _run(_only(5, '$chain r9c7 r2c2 $decoys'), simpleColouring);
      expect(r.found, isFalse);
      expect(r.changes, isEmpty);
    });

    test('trap near miss: a cell seeing two cells of the same colour', () {
      // A, B and C as above (A and C one colour). r1c7 sees A by row 1 and C by column 7, both
      // the same colour, so nothing follows. r1c4 and r9c7 keep those houses from being links.
      final r = _run(
        _only(5, 'r1c1 r6c1 r6c7 r1c7 r1c4 r9c7'),
        simpleColouring,
      );
      expect(r.found, isFalse);
      expect(r.changes, isEmpty);
    });

    // Colour wrap. Links A=r1c1 - B=r1c5 (row 1) - C=r5c5 (column 5) - D=r5c2 (row 5) -
    // E=r2c2 (column 2): A, C and E one colour. A and E see each other by box 1, which has a
    // third place (r3c3) so is no link, so that colour is false and all three lose the 5.
    const links = 'r1c1 r1c5 r5c5 r5c2 r2c2';

    test('wrap: two cells of one colour seeing each other', () {
      final r = _run(_only(5, '$links r3c3'), simpleColouring);
      expect(r.found, isTrue);
      expect(r.changes, ['r1c1<>5', 'r2c2<>5', 'r5c5<>5']);
    });

    test('wrap near miss: a third place in row 5 breaks a link', () {
      // r5c9 joins C and D in row 5, so E falls out of the cluster of A, B and C. Nobody of
      // one colour sees another, and no outside cell sees both colours of either cluster.
      final r = _run(_only(5, '$links r3c3 r5c9'), simpleColouring);
      expect(r.found, isFalse);
      expect(r.changes, isEmpty);
    });
  });
}

/// What one run of a technique did: whether it reported a change, and the changes it made, as
/// `r2c1=5` for a placement then `r1c1<>5` for each removed candidate (a placed cell's own
/// candidates left out), in cell order.
typedef _Run = ({bool found, List<String> changes});

_Run _run(
  Map<String, String> position,
  bool Function(CandidateGrid) technique,
) {
  final grid = CandidateGrid.position(List.filled(cellCount, 0), [
    for (var cell = 0; cell < cellCount; cell++)
      _mask(position[_name(cell)] ?? ''),
  ]);
  final numbers = [...grid.numbers];
  final candidates = [...grid.candidates];
  final found = technique(grid);
  final placed = [
    for (var cell = 0; cell < cellCount; cell++)
      if (grid.numbers[cell] != numbers[cell])
        '${_name(cell)}=${grid.numbers[cell]}',
  ];
  final removed = [
    for (var cell = 0; cell < cellCount; cell++)
      if (grid.numbers[cell] == numbers[cell])
        for (var n = 1; n <= 9; n++)
          if ((candidates[cell] & ~grid.candidates[cell]) & (1 << (n - 1)) != 0)
            '${_name(cell)}<>$n',
  ];
  return (found: found, changes: [...placed, ...removed]);
}

/// A position where only [digit] is a candidate, in the space-separated [cells].
Map<String, String> _only(int digit, String cells) => {
  for (final cell in cells.split(' ')) cell: '$digit',
};

int _mask(String digits) => digits
    .split('')
    .where((d) => d.isNotEmpty)
    .fold(0, (m, d) => m | 1 << (int.parse(d) - 1));

String _name(int cell) => 'r${rowOf(cell) + 1}c${columnOf(cell) + 1}';
