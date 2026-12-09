import 'package:plainsimplegames_core/games/sudoku/grid.dart';
import 'package:test/test.dart';

import 'fixtures.dart';

void main() {
  // The puzzle's first given and its first two empty cells.
  final given = fresh.cells.indexWhere((n) => n != 0);
  final a = empties[0];
  final b = empties[1];

  test('invalid move values are never legal', () {
    for (final code in [-1, 0, 2, 3, 81 << 2 | 1 << 9, 1 | 1 << 9, 1 << 13]) {
      expect(rules.isLegal(fresh, cast(code)), isFalse, reason: '$code');
    }
  });

  test('put: not on a given, not the number already there', () {
    final n = fresh.cells[given];
    expect(rules.isLegal(fresh, put(given, n)), isFalse);
    expect(rules.isLegal(fresh, put(given, n % 9 + 1)), isFalse);
    expect(rules.isLegal(fresh, put(a, solution[a])), isTrue);
    final s = play(fresh, put(a, solution[a]));
    expect(rules.isLegal(s, put(a, solution[a])), isFalse);
    // Writing over another number is legal.
    expect(rules.isLegal(s, put(a, wrong(a))), isTrue);
  });

  test('put: a number that clashes is legal', () {
    final clash = peers[a].firstWhere((p) => fresh.cells[p] != 0);
    expect(rules.isLegal(fresh, put(a, fresh.cells[clash])), isTrue);
    final s = play(fresh, put(a, fresh.cells[clash]));
    expect(clashes(s.cells, a), isTrue);
  });

  test('erase: not a given; a number or a note to take away', () {
    expect(rules.isLegal(fresh, erase(given)), isFalse);
    expect(rules.isLegal(fresh, erase(a)), isFalse);
    expect(rules.isLegal(play(fresh, put(a, 1)), erase(a)), isTrue);
    expect(rules.isLegal(play(fresh, noteOn(a, 4)), erase(a)), isTrue);
  });

  test('notes: only on an empty cell; on when off, off when on', () {
    expect(rules.isLegal(fresh, noteOn(given, 1)), isFalse);
    expect(rules.isLegal(fresh, noteOff(given, 1)), isFalse);
    expect(rules.isLegal(fresh, noteOn(a, 1)), isTrue);
    expect(rules.isLegal(fresh, noteOff(a, 1)), isFalse);
    final noted = play(fresh, noteOn(a, 1));
    expect(rules.isLegal(noted, noteOn(a, 1)), isFalse);
    expect(rules.isLegal(noted, noteOff(a, 1)), isTrue);
    expect(rules.isLegal(noted, noteOn(a, 2)), isTrue);
    final filled = play(fresh, put(b, solution[b]));
    expect(rules.isLegal(filled, noteOn(b, 1)), isFalse);
    expect(rules.isLegal(filled, noteOff(b, solution[b])), isFalse);
  });

  test('nothing is legal once the game is won', () {
    final won = playAll(fresh, fill());
    final moves = [
      for (var c = 0; c < 81; c++) ...[
        erase(c),
        for (var n = 1; n <= 9; n++) ...[
          put(c, n),
          noteOn(c, n),
          noteOff(c, n),
        ],
      ],
    ];
    expect(moves.where((m) => rules.isLegal(won, m)), isEmpty);
    // The same board one move earlier still takes them.
    final almost = playAll(fresh, fill().sublist(1));
    expect(
      rules.isLegal(almost, put(empties[0], solution[empties[0]])),
      isTrue,
    );
    expect(rules.isLegal(almost, erase(empties[1])), isTrue);
  });
}
