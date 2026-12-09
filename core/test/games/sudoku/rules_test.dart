import 'package:plainsimplegames_core/engine/rules.dart';
import 'package:plainsimplegames_core/games/sudoku/grid.dart';
import 'package:test/test.dart';

import 'fixtures.dart';

void main() {
  group('outcome', () {
    test('a fresh game and a half-full board are playing', () {
      expect(rules.outcome(fresh), Outcome.playing);
      final half = playAll(fresh, fill().sublist(0, 20));
      expect(rules.outcome(half), Outcome.playing);
    });

    test('a full board with no clash is won, and only then', () {
      final moves = fill();
      final almost = playAll(fresh, moves.sublist(0, moves.length - 1));
      expect(rules.outcome(almost), Outcome.playing);
      expect(rules.outcome(play(almost, moves.last)), Outcome.won);
    });

    test('a full board with a clash is not won, and fixing it wins', () {
      final last = empties.last;
      final full = playAll(fresh, fill(except: last, number: wrong(last)));
      expect(full.cells, everyElement(isNot(0)));
      expect(clashes(full.cells, last), isTrue);
      expect(rules.outcome(full), Outcome.playing);
      expect(rules.outcome(play(full, put(last, solution[last]))), Outcome.won);
    });

    test('never lost: a board full of wrong numbers still plays', () {
      var s = fresh;
      for (final c in empties) {
        s = play(s, put(c, wrong(c)));
      }
      expect(rules.outcome(s), Outcome.playing);
    });
  });

  test('hash: a frozen value for one start state (sheet §3)', () {
    final start = rules.start(easy, rules.deal(easy, 0));
    expect(rules.hash(start), 3743210510);
  });

  test('hash covers cells, givens and both bytes of the notes', () {
    final a = empties.first;
    final hashes = {
      rules.hash(fresh),
      rules.hash(play(fresh, put(a, 1))),
      rules.hash(play(fresh, put(a, 2))),
      rules.hash(play(fresh, noteOn(a, 1))),
      rules.hash(play(fresh, noteOn(a, 9))),
      rules.hash(play(fresh, noteOn(empties[1], 1))),
      // The same numbers, but as givens instead of written in.
      rules.hash(
        rules.start(
          easy,
          rules.decodeDeal(
            String.fromCharCodes([
              for (final n in play(fresh, put(a, solution[a])).cells) 0x30 + n,
            ]),
          ),
        ),
      ),
      rules.hash(play(fresh, put(a, solution[a]))),
    };
    expect(hashes, hasLength(8));
  });
}
