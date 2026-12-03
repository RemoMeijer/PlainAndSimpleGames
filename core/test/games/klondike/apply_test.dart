import 'package:plainsimplegames_core/games/klondike/move.dart';
import 'package:plainsimplegames_core/games/klondike/options.dart';
import 'package:plainsimplegames_core/games/klondike/state.dart';
import 'package:test/test.dart';

import 'fixtures.dart';

const _draw = KlondikeMove.draw();
const _recycle = KlondikeMove.recycle();
const _draw3 = KlondikeOptions(draw: DrawCount.three);
const _draw1 = KlondikeOptions(draw: DrawCount.one);

/// Plays [m] after checking that it is legal (apply is only called then), and checks that [s]
/// is left exactly as it was (docs/ARCHITECTURE.md §10).
KlondikeState _play(KlondikeState s, KlondikeMove m) {
  expect(rules.isLegal(s, m), isTrue, reason: 'move ${m.code} is legal');
  final before = snapshot(s);
  final after = rules.apply(s, m);
  expect(snapshot(s), before, reason: 'apply left its input unchanged');
  return after;
}

/// Draws until the stock is empty: the waste after each draw, and the state at the end.
(List<List<int>>, KlondikeState) _drawAll(KlondikeState s) {
  final wastes = <List<int>>[];
  while (s.piles[stockPile].isNotEmpty) {
    s = _play(s, _draw);
    wastes.add(s.piles[wastePile]);
  }
  return (wastes, s);
}

void main() {
  group('draw', () {
    test('draw 1 takes the stock\'s top card', () {
      final once = _play(board(piles: {0: '2c 3c 4c'}), _draw);
      expect(once.piles[0], cards('2c 3c'));
      expect(once.piles[1], cards('4c'));
      expect((once.fan, once.moves), (1, 1));
      final twice = _play(once, _draw);
      expect(twice.piles[0], cards('2c'));
      expect(twice.piles[1], cards('4c 3c'));
      expect((twice.fan, twice.moves), (1, 2));
    });

    test(
      'draw 3 takes cards one at a time, so the last one taken is on top',
      () {
        final start = board(
          piles: {0: 'Ac 2c 3c 4c 5c', 1: 'Kd'},
          draw: DrawCount.three,
        );
        final once = _play(start, _draw);
        expect(once.piles[0], cards('Ac 2c'));
        expect(once.piles[1], cards('Kd 5c 4c 3c'));
        expect(once.fan, 3);
        // Two cards left: both come, and the fan shows two.
        final twice = _play(once, _draw);
        expect(twice.piles[0], isEmpty);
        expect(twice.piles[1], cards('Kd 5c 4c 3c 2c Ac'));
        expect((twice.fan, twice.moves), (2, 2));
      },
    );

    test('draw 3 with one card left draws that one', () {
      final s = _play(
        board(piles: {0: '9h', 1: 'Kd'}, draw: DrawCount.three, fan: 3),
        _draw,
      );
      expect(s.piles[0], isEmpty);
      expect(s.piles[1], cards('Kd 9h'));
      expect(s.fan, 1);
    });
  });

  group('recycle', () {
    test('the waste, reversed, becomes the stock', () {
      final s = _play(
        board(piles: {1: 'Ac 2c 3c'}, fan: 2, recycles: 4, moves: 9),
        _recycle,
      );
      expect(s.piles[0], cards('3c 2c Ac'));
      expect(s.piles[1], isEmpty);
      expect((s.recycles, s.fan, s.moves), (5, 0, 10));
    });

    for (final options in [_draw1, _draw3]) {
      test(
        'draw ${options.draw.cards}: cards come out in the same order again',
        () {
          final start = rules.start(options, rules.deal(options, 42));
          final (first, emptied) = _drawAll(start);
          expect(first, hasLength(options.draw == DrawCount.one ? 24 : 8));
          final recycled = _play(emptied, _recycle);
          expect(recycled.piles[0], start.piles[0]);
          expect(recycled.recycles, 1);
          expect(_drawAll(recycled).$1, first);
        },
      );
    }
  });

  group('move', () {
    test('a run keeps its order, and the card under it turns over', () {
      final s = _play(
        board(piles: {7: '2c 9d 8s 7h', 6: 'Tc'}, down: {7: 1}),
        move(7, 6, 3),
      );
      expect(s.piles[6], cards('Tc 9d 8s 7h'));
      expect(s.piles[7], cards('2c'));
      expect(s.down, [0, 0, 0, 0, 0, 0, 0]);
    });

    test('a column\'s last face-up card leaving turns over the next (C4)', () {
      final s = _play(
        board(piles: {8: '2c 3c Kh'}, down: {8: 2, 12: 4}),
        move(8, 6),
      );
      expect(s.piles[8], cards('2c 3c'));
      expect(s.piles[6], cards('Kh'));
      expect(s.down, [0, 0, 1, 0, 0, 0, 4]);
    });

    test('a run leaving face-down cards only turns one over', () {
      final s = _play(
        board(piles: {9: '2c 3c 4c 9d 8s', 6: 'Tc'}, down: {9: 3}),
        move(9, 6, 2),
      );
      expect(s.down, [0, 0, 0, 2, 0, 0, 0]);
    });

    test('no turn-over while face-up cards are left', () {
      final s = _play(
        board(piles: {7: '2c 7h 6s', 6: '7d'}, down: {7: 1}),
        move(7, 6),
      );
      expect(s.piles[7], cards('2c 7h'));
      expect(s.down, [0, 1, 0, 0, 0, 0, 0]);
    });

    test('no turn-over on an emptied column', () {
      final one = _play(board(piles: {6: 'Kh'}), move(6, 7));
      expect(one.piles[6], isEmpty);
      expect(one.down, [0, 0, 0, 0, 0, 0, 0]);
      final run = _play(board(piles: {7: 'Kh Qs'}), move(7, 12, 2));
      expect(run.piles[7], isEmpty);
      expect(run.piles[12], cards('Kh Qs'));
      expect(run.down, [0, 0, 0, 0, 0, 0, 0]);
    });

    test('the target column\'s face-down cards stay face down', () {
      final s = _play(
        board(piles: {6: '9s 2d 8h', 7: '7s'}, down: {6: 2}),
        move(7, 6),
      );
      expect(s.piles[6], cards('9s 2d 8h 7s'));
      expect(s.down, [2, 0, 0, 0, 0, 0, 0]);
    });

    test('waste → foundation and foundation → column', () {
      final up = _play(board(piles: {1: '5d Ac'}), move(1, 2));
      expect(up.piles[1], cards('5d'));
      expect(up.piles[2], cards('Ac'));
      final down = _play(
        board(piles: {4: 'Ah 2h 3h 4h 5h', 6: '6s'}),
        move(4, 6),
      );
      expect(down.piles[4], cards('Ah 2h 3h 4h'));
      expect(down.piles[6], cards('6s 5h'));
    });
  });

  group('fan (C10)', () {
    test('each card taken from the waste leaves one less of the last draw', () {
      var s = _play(
        board(piles: {0: 'Ac 2c 3c', 1: '4c'}, draw: DrawCount.three),
        _draw,
      );
      expect(s.piles[1], cards('4c 3c 2c Ac'));
      final fans = [s.fan];
      for (var i = 0; i < 4; i++) {
        s = _play(s, move(1, 2));
        fans.add(s.fan);
      }
      expect(fans, [3, 2, 1, 0, 0]);
      expect(s.piles[2], cards('Ac 2c 3c 4c'));
    });

    test('moves that don\'t take from the waste keep it', () {
      final start = board(
        piles: {1: '9d', 6: 'As', 4: 'Ah 2h', 7: '3s'},
        draw: DrawCount.three,
        fan: 2,
      );
      expect(_play(start, move(6, 5)).fan, 2);
      expect(_play(start, move(4, 7)).fan, 2);
    });
  });

  group('moves (C11)', () {
    final cases = {
      'draw': (board(piles: {0: '5h'}, moves: 41), _draw),
      'recycle': (board(piles: {1: '5h'}, moves: 41), _recycle),
      'waste → foundation': (board(piles: {1: 'Ad'}, moves: 41), move(1, 3)),
      'column → column': (
        board(piles: {6: 'Kc Qd', 7: 'Kh'}, moves: 41),
        move(6, 8, 2),
      ),
      'foundation → column': (
        board(piles: {5: 'As 2s', 6: '3h'}, moves: 41),
        move(5, 6),
      ),
    };
    for (final MapEntry(key: what, value: (state, m)) in cases.entries) {
      test('$what counts one', () {
        final after = _play(state, m);
        expect(after.moves, 42);
        expect(after.draw, state.draw);
      });
    }
  });

  group('reuse', () {
    void expectReused(KlondikeState before, KlondikeMove m, Set<int> touched) {
      final after = _play(before, m);
      for (var p = 0; p < pileCount; p++) {
        expect(
          identical(after.piles[p], before.piles[p]),
          !touched.contains(p),
          reason: 'pile $p',
        );
      }
      for (final p in touched) {
        expect(() => after.piles[p].add(0), throwsUnsupportedError);
      }
      expect(() => after.piles[0] = const [], throwsUnsupportedError);
    }

    final full = board(
      piles: {
        0: '2h 3h',
        1: '4h 6h',
        2: 'Ac',
        3: 'Ad',
        4: 'Ah',
        5: 'As',
        6: '9d',
        7: '8c',
        8: 'Kh',
        9: '2c',
        10: '3c',
        11: '2s',
        12: '7s',
      },
    );

    test('draw replaces only stock and waste', () {
      expectReused(full, _draw, {0, 1});
    });

    test('recycle replaces only stock and waste', () {
      expectReused(board(piles: {1: '4s', 6: 'Kh', 2: 'Ac'}), _recycle, {0, 1});
    });

    test('a move replaces only its two piles', () {
      expectReused(full, move(7, 6), {6, 7});
      expectReused(full, move(9, 2), {2, 9});
      expectReused(full, move(3, 11), {3, 11});
      expectReused(full, move(1, 12), {1, 12});
    });
  });
}
