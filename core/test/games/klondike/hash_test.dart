import 'package:plainsimplegames_core/games/klondike/move.dart';
import 'package:plainsimplegames_core/games/klondike/options.dart';
import 'package:plainsimplegames_core/games/klondike/state.dart';
import 'package:test/test.dart';

import 'fixtures.dart';

KlondikeState _start(int seed, DrawCount draw) {
  final options = KlondikeOptions(draw: draw);
  return rules.start(options, rules.deal(options, seed));
}

// Frozen forever (docs/ARCHITECTURE.md §7): saves store the hash and compare it after a replay. A
// failing value means old saves no longer load: fix the code, never the value. Each was
// computed from the sheet, not from this code: §3's byte order over §4's layout of the PCG32
// reference shuffle.
void main() {
  group('frozen values', () {
    test('the start of seed 42, draw 1', () {
      expect(rules.hash(_start(42, DrawCount.one)), 2107234475);
    });

    test('the start of seed 4711, draw 3', () {
      expect(rules.hash(_start(4711, DrawCount.three)), 562661169);
    });

    // Starts have an empty waste and foundations and no recycles; this covers them too, with a
    // recycles value that needs all four bytes.
    test('a hand-built state with every field in use', () {
      final state = KlondikeState(
        piles: const [
          [5, 6],
          [7, 8, 9],
          [0, 1],
          [13],
          [],
          [39, 40, 41],
          [],
          [51, 50],
          [12, 24],
          [3],
          [],
          [],
          [25],
        ],
        down: const [0, 1, 0, 0, 0, 0, 0],
        draw: DrawCount.three,
        recycles: 0x01020304,
        fan: 2,
        moves: 99,
      );
      expect(rules.hash(state), 3954789934);
    });
  });

  group('what is hashed', () {
    final start = _start(42, DrawCount.one);
    final hash = rules.hash(start);

    test('fan and moves are not: they never change what is legal', () {
      for (final fan in [0, 1, 2, 3]) {
        for (final moves in [0, 1, 255, 256, 99999]) {
          final other = copyWith(start, fan: fan, moves: moves);
          expect(rules.hash(other), hash, reason: 'fan $fan, moves $moves');
        }
      }
    });

    test('a draw, a recycle and a move change it; fan alone does not', () {
      final drawn = rules.apply(start, const KlondikeMove.draw());
      expect(rules.hash(drawn), isNot(hash));
      expect(rules.hash(copyWith(drawn, fan: 0, moves: 0)), rules.hash(drawn));
    });

    test('the draw count is', () {
      expect(rules.hash(copyWith(start, draw: DrawCount.three)), isNot(hash));
    });

    test('recycles is, as four bytes', () {
      final values = [0, 1, 255, 256, 1 << 16, 1 << 24];
      final hashes = {
        for (final r in values) rules.hash(copyWith(start, recycles: r)),
      };
      expect(hashes, hasLength(values.length));
    });

    test('the down counts are', () {
      final up = board(piles: {6: 'Kh Qs'});
      final down = board(piles: {6: 'Kh Qs'}, down: {6: 1});
      expect(rules.hash(up), isNot(rules.hash(down)));
    });

    test('pile lengths are: the same cards split differently differ', () {
      final apart = board(piles: {6: 'Kh', 7: 'Qs'});
      final together = board(piles: {6: 'Kh Qs'});
      expect(rules.hash(apart), isNot(rules.hash(together)));
    });

    test('card order within a pile is', () {
      final one = board(piles: {1: 'Kh Qs'});
      final other = board(piles: {1: 'Qs Kh'});
      expect(rules.hash(one), isNot(rules.hash(other)));
    });
  });
}
