import 'package:plainsimplegames_core/engine/session.dart';
import 'package:plainsimplegames_core/games/sudoku/grid.dart';
import 'package:plainsimplegames_core/games/sudoku/state.dart';
import 'package:test/test.dart';

import 'fixtures.dart';

void main() {
  final a = empties[0];
  final n = solution[a];
  final other = n % 9 + 1;
  final emptyPeers = [
    for (final p in peers[a])
      if (fresh.cells[p] == 0) p,
  ];
  final farAway = empties.firstWhere((c) => c != a && !sees(a, c));

  /// Marks n and [other] on every empty peer of [a] and on [farAway], and two marks in [a].
  SudokuState noted() => playAll(fresh, [
    noteOn(a, n),
    noteOn(a, other),
    for (final c in [...emptyPeers, farAway]) ...[
      noteOn(c, n),
      noteOn(c, other),
    ],
  ]);

  test('notes go on and off one mark at a time', () {
    final s = play(fresh, noteOn(a, 3));
    expect(s.notes[a], 1 << 2);
    expect(s.hasNote(a, 3), isTrue);
    final t = play(s, noteOn(a, 9));
    expect(t.notes[a], 1 << 2 | 1 << 8);
    expect(play(t, noteOff(a, 3)).notes[a], 1 << 8);
  });

  test('put tidies exactly the cell and its peers', () {
    expect(emptyPeers, isNotEmpty);
    final before = noted();
    final after = play(before, put(a, n));
    expect(after.cells[a], n);
    final bit = 1 << (n - 1);
    for (var c = 0; c < 81; c++) {
      final expected = c == a
          ? 0
          : sees(a, c)
          ? before.notes[c] & ~bit
          : before.notes[c];
      expect(after.notes[c], expected, reason: 'cell $c');
    }
    // The other mark stays on the peers, and n stays where a doesn't see it.
    expect(after.hasNote(emptyPeers.first, other), isTrue);
    expect(after.hasNote(farAway, n), isTrue);
  });

  test('a clashing put tidies the same way', () {
    final s = play(noted(), put(a, other));
    for (final p in emptyPeers) {
      expect(s.hasNote(p, other), isFalse);
      expect(s.hasNote(p, n), isTrue);
    }
  });

  test('undo brings the tidied notes back', () {
    final session = Session(
      rules: rules,
      options: easy,
      seed: 0,
      deal: rules.decodeDeal(puzzle),
    );
    for (final c in [a, ...emptyPeers]) {
      session.play([noteOn(c, n)]);
    }
    final before = List.of(session.state.notes);
    expect(session.play([put(a, n)]), isNotNull);
    expect(session.state.notes, isNot(before));
    expect(session.undo(), isTrue);
    expect(session.state.notes, before);
    expect(session.state.cells[a], 0);
  });

  test('erase empties the number and every mark', () {
    final filled = play(fresh, put(a, n));
    expect(play(filled, erase(a)).cells[a], 0);
    final marked = play(play(fresh, noteOn(a, 1)), noteOn(a, 5));
    final erased = play(marked, erase(a));
    expect(erased.notes[a], 0);
    expect(erased.cells, fresh.cells);
  });

  test('a move shares what it did not change', () {
    final s = play(fresh, noteOn(a, 1));
    expect(identical(s.given, fresh.given), isTrue);
    expect(identical(s.cells, fresh.cells), isTrue);
    // No mark to tidy: the notes are shared too.
    final t = play(fresh, put(a, n));
    expect(identical(t.notes, fresh.notes), isTrue);
    expect(identical(t.given, fresh.given), isTrue);
    expect(identical(play(s, erase(a)).cells, s.cells), isTrue);
  });
}
