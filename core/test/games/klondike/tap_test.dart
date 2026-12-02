import 'package:plainsimplegames_core/engine/rng.dart';
import 'package:plainsimplegames_core/games/klondike/options.dart';
import 'package:plainsimplegames_core/games/klondike/move.dart';
import 'package:plainsimplegames_core/games/klondike/state.dart';
import 'package:plainsimplegames_core/games/klondike/tap.dart';
import 'package:test/test.dart';

import 'fixtures.dart';

void main() {
  group('stock', () {
    test('draws when the stock has cards, at any index', () {
      final s = board(piles: {0: 'Ac 2c', 1: '5d'});
      for (final index in [-1, 0, 1, 5, 99]) {
        expect(bestTarget(s, stockPile, index), rules.decodeMove(1));
      }
    });

    test('recycles when the stock is empty and the waste is not', () {
      final s = board(piles: {1: '5d'});
      expect(bestTarget(s, stockPile, 0), rules.decodeMove(2));
    });

    test('nothing when both are empty', () {
      expect(bestTarget(board(piles: {6: 'Ks'}), stockPile, 0), isNull);
    });
  });

  group('waste', () {
    final s = board(
      piles: {1: '5c 6d 7h', 6: '8c', 7: '7s'},
      draw: DrawCount.three,
      fan: 3,
    );

    test('the top card responds', () {
      expect(bestTarget(s, wastePile, 2), move(1, 6));
    });

    test('covered fanned cards do not, even when they would fit', () {
      expect(bestTarget(s, wastePile, 1), isNull);
      expect(bestTarget(s, wastePile, 0), isNull);
    });

    test('goes to its foundation before a column', () {
      final t = board(piles: {1: '2c', 2: 'Ac', 6: '3d'});
      expect(bestTarget(t, wastePile, 0), move(1, 2));
    });
  });

  group('column card', () {
    test('foundation before a column that it also fits', () {
      final s = board(piles: {2: 'Ac', 6: '2c', 7: '3d'});
      expect(bestTarget(s, 6, 0), move(6, 2));
    });

    test(
      'only the top card goes to the foundation, a run goes to a column',
      () {
        final s = board(piles: {2: 'Ac 2c', 6: '4h 3c', 7: '5s'});
        expect(bestTarget(s, 6, 1), move(6, 2));
        expect(bestTarget(s, 6, 0), move(6, 7, 2));
      },
    );

    test('the first non-empty column in pile order 6 to 12', () {
      final t = board(piles: {7: '7h', 9: '8s', 10: '8c', 12: '8s'});
      expect(bestTarget(t, 7, 0), move(7, 9));
      final u = board(piles: {12: '7h', 9: '8s', 10: '8c', 6: '8s'});
      expect(bestTarget(u, 12, 0), move(12, 6));
    });

    test('the leftmost empty column takes a king', () {
      final s = board(piles: {1: 'Kh', 6: '2c', 9: '3c'});
      expect(bestTarget(s, wastePile, 0), move(1, 7));
      final t = board(piles: {6: '3c Kd', 7: '5c'}, down: {6: 1});
      expect(bestTarget(t, 6, 1), move(6, 8));
    });

    test('a king at the bottom of a column walks to the next empty one on its right, wrapping', () {
      final s = board(piles: {6: 'Kd Qs', 7: '5c'});
      expect(bestTarget(s, 6, 0), move(6, 8, 2));
      final last = board(piles: {12: 'Kd', 6: '5c'});
      expect(bestTarget(last, 12, 0), move(12, 7, 1));
      final full = board(
        piles: {for (var p = 6; p <= 12; p++) p: p == 9 ? 'Kd' : '5c'},
      );
      expect(bestTarget(full, 9, 0), isNull);
    });

    test('a king that has face-down cards under it does move', () {
      final s = board(piles: {6: '3c Kd Qs'}, down: {6: 1});
      expect(bestTarget(s, 6, 1), move(6, 7, 2));
    });

    test('a king at the bottom can still go to its foundation', () {
      final s = board(
        piles: {6: 'Kc', 2: 'Ac 2c 3c 4c 5c 6c 7c 8c 9c Tc Jc Qc'},
      );
      expect(bestTarget(s, 6, 0), move(6, 2));
    });

    test('face-down cards give nothing', () {
      final s = board(
        piles: {6: '5c 6d', 7: '7s', 2: 'Ac 2c 3c 4c'},
        down: {6: 1},
      );
      expect(bestTarget(s, 6, 0), isNull);
      expect(bestTarget(s, 6, 1), move(6, 7));
    });

    test('nothing legal gives null', () {
      final s = board(piles: {6: '5c', 7: '9d'});
      expect(bestTarget(s, 6, 0), isNull);
    });
  });

  group('foundation top card', () {
    test('goes to the first column it fits', () {
      final s = board(piles: {2: 'Ac 2c', 7: '3d', 9: '3h'});
      expect(bestTarget(s, 2, 1), move(2, 7));
      final t = board(piles: {2: 'Ac 2c', 12: '3d', 9: '3h'});
      expect(bestTarget(t, 2, 1), move(2, 9));
    });

    test('only the top card responds', () {
      final s = board(piles: {2: 'Ac 2c', 7: '3d'});
      expect(bestTarget(s, 2, 0), isNull);
    });

    test('a king goes to the leftmost empty column', () {
      final s = board(piles: {2: suitRun('c'), 3: 'Ad', 6: '5h', 7: '4s'});
      expect(bestTarget(s, 2, 12), move(2, 8));
    });

    test('nothing when no column fits', () {
      final s = board(piles: {3: 'Ad 2d', 6: '9c'});
      expect(bestTarget(s, 3, 1), isNull);
    });
  });

  group('no input', () {
    final s = board(piles: {0: 'Ac', 1: '3c', 2: 'Ac', 6: '5c', 7: '6d'});

    test('out-of-range piles and indices', () {
      for (final (pile, index) in [
        (-1, 0),
        (13, 0),
        (99, 0),
        (6, -1),
        (6, 1),
        (6, 99),
        (1, 1),
        (1, -1),
        (2, 1),
      ]) {
        expect(bestTarget(s, pile, index), isNull, reason: '$pile/$index');
      }
    });

    test('empty piles', () {
      final e = board(piles: {6: 'Ks'});
      for (var pile = 1; pile < 13; pile++) {
        if (pile == 6) continue;
        expect(bestTarget(e, pile, 0), isNull, reason: 'pile $pile');
      }
    });

    test('a won game', () {
      final won = board(
        piles: {
          2: suitRun('c'),
          3: suitRun('d'),
          4: suitRun('h'),
          5: suitRun('s'),
        },
      );
      expect(bestTarget(won, 2, 12), isNull);
      expect(bestTarget(won, stockPile, 0), isNull);
    });

    test('a run of more than 13 cards', () {
      // Not a run a game makes, but constructible. Ac would fit on 2h, so without the cap a count
      // of 16 would reach KlondikeMove.move, whose assert needs a count of at most 15.
      final tall = board(piles: {6: '${suitRun('c')} Ad 2d 3d', 7: '2h'});
      for (final index in [0, 1, 2]) {
        expect(bestTarget(tall, 6, index), isNull, reason: 'index $index');
      }
    });
  });

  group('random playouts', () {
    for (final draw in DrawCount.values) {
      for (final seed in [1, 2, 3, 4]) {
        test('seed $seed, draw ${draw.cards}: every tap is null or legal', () {
          final options = KlondikeOptions(draw: draw);
          var s = rules.start(options, rules.deal(options, seed));
          final rng = Rng(seed);
          for (var step = 0; step < 150; step++) {
            _checkTaps(s);
            final legal = legalMoves(s);
            if (legal.isEmpty) break;
            // Half of the steps play what a tap would, so the foundations fill up.
            KlondikeMove? m;
            if (rng.nextInt(2) == 0) {
              m = bestTarget(s, rng.nextInt(pileCount), rng.nextInt(14));
            }
            s = rules.apply(s, m ?? legal[rng.nextInt(legal.length)]);
          }
        });
      }
    }
  });
}

/// Every pile and index, in and out of range, gives null or a legal move.
void _checkTaps(KlondikeState s) {
  for (var pile = -1; pile <= pileCount; pile++) {
    for (var index = -1; index < 14; index++) {
      final m = bestTarget(s, pile, index);
      if (m != null) {
        expect(rules.isLegal(s, m), isTrue, reason: 'tap $pile/$index');
      }
    }
  }
}
