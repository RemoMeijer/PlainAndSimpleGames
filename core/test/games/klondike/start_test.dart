import 'package:plainsimplegames_core/games/klondike/options.dart';
import 'package:plainsimplegames_core/games/klondike/rules.dart';
import 'package:plainsimplegames_core/games/klondike/state.dart';
import 'package:test/test.dart';

const _rules = KlondikeRules();
const _draw1 = KlondikeOptions(draw: DrawCount.one);
const _draw3 = KlondikeOptions(draw: DrawCount.three);

// Pile numbers are written out as literals on purpose, so these tests pin the sheet's layout
// (§3: 0 stock, 1 waste, 2–5 foundations, 6–12 columns) instead of repeating the constants.

/// Cards per pile after `start`, by pile number.
const _startSizes = [24, 0, 0, 0, 0, 0, 1, 2, 3, 4, 5, 6, 7];

/// A hand-built draw-1 state with fresh counters.
KlondikeState _state(List<List<int>> piles, List<int> down) => KlondikeState(
  piles: piles,
  down: down,
  draw: DrawCount.one,
  recycles: 0,
  fan: 0,
  moves: 0,
);

List<int> _range(int from, int to) => [for (var i = from; i <= to; i++) i];

void main() {
  group('start on the identity deal', () {
    final state = _rules.start(_draw1, _rules.decodeDeal(_range(0, 51)));

    test('columns are consecutive slices, column c with c + 1 cards', () {
      expect(state.piles[6], [0]);
      expect(state.piles[7], [1, 2]);
      expect(state.piles[8], [3, 4, 5]);
      expect(state.piles[9], [6, 7, 8, 9]);
      expect(state.piles[10], [10, 11, 12, 13, 14]);
      expect(state.piles[11], [15, 16, 17, 18, 19, 20]);
      expect(state.piles[12], [21, 22, 23, 24, 25, 26, 27]);
    });

    test('the stock is d[28..51] in order, so d[51] is drawn first', () {
      expect(state.piles[0], _range(28, 51));
      expect(state.piles[0].last, 51);
    });

    test('waste and foundations are empty', () {
      for (final pile in [1, 2, 3, 4, 5]) {
        expect(state.piles[pile], isEmpty, reason: 'pile $pile');
      }
    });
  });

  group('start on a shuffled deal (seed 4711)', () {
    final deal = _rules.deal(_draw1, 4711);
    final d = deal.cards;
    final state = _rules.start(_draw1, deal);

    // Written out by hand from the seed-4711 vector in deal_test.dart, as sheet §4 lays it out.
    test('columns and stock are the slices of sheet §4', () {
      expect(state.piles.sublist(6), [
        [48],
        [0, 26],
        [36, 7, 27],
        [50, 16, 24, 51],
        [23, 4, 15, 17, 25],
        [44, 22, 31, 12, 45, 18],
        [14, 38, 30, 29, 37, 28, 9],
      ]);
      expect(state.piles[0], d.sublist(28));
      expect(state.piles[0].last, 6);
    });

    test('every card is dealt exactly once', () {
      final all = [for (final pile in state.piles) ...pile]..sort();
      expect(all, _range(0, 51));
    });
  });

  for (final seed in [0, 42, 4711, 0xFFFFFFFF]) {
    group('start on seed $seed', () {
      final deal = _rules.deal(_draw1, seed);
      final state = _rules.start(_draw1, deal);

      test('pile sizes: stock 24, waste 0, foundations 0, columns 1–7', () {
        expect(state.piles.map((p) => p.length), _startSizes);
      });

      test('only each column top is face up: down counts 0–6', () {
        expect(state.down, [0, 1, 2, 3, 4, 5, 6]);
      });

      test('counters start at 0', () {
        expect(state.recycles, 0);
        expect(state.fan, 0);
        expect(state.moves, 0);
      });

      test('draw is copied from the options; the piles are the same', () {
        final three = _rules.start(_draw3, deal);
        expect(state.draw, DrawCount.one);
        expect(three.draw, DrawCount.three);
        expect(three.piles, state.piles);
        expect(three.down, state.down);
      });
    });
  }

  group('immutability', () {
    final state = _rules.start(_draw1, _rules.deal(_draw1, 0));

    test('no pile can be changed', () {
      for (final (pile, cards) in state.piles.indexed) {
        expect(
          () => cards.add(0),
          throwsUnsupportedError,
          reason: 'pile $pile',
        );
        if (cards.isNotEmpty) {
          expect(
            () => cards[0] = 0,
            throwsUnsupportedError,
            reason: 'pile $pile',
          );
          expect(
            cards.removeLast,
            throwsUnsupportedError,
            reason: 'pile $pile',
          );
        }
      }
    });

    test('the pile list and the down counts can not be changed', () {
      expect(() => state.piles[1] = [0], throwsUnsupportedError);
      expect(() => state.piles.add([]), throwsUnsupportedError);
      expect(() => state.down[0] = 1, throwsUnsupportedError);
      expect(() => state.down.add(0), throwsUnsupportedError);
    });

    test(
      'changing the list a deal was read from does not change the state',
      () {
        final json = _range(0, 51);
        final read = _rules.start(_draw1, _rules.decodeDeal(json));
        json.setAll(0, _range(0, 51).reversed);
        expect(read.piles[6], [0]);
        expect(read.piles[12], _range(21, 27));
        expect(read.piles[0], _range(28, 51));
      },
    );

    test(
      'the constructor copies the pile list and down, but keeps each pile',
      () {
        final stock = List<int>.unmodifiable([5, 6]);
        final piles = List<List<int>>.filled(13, const []);
        piles[0] = stock;
        final down = List.filled(7, 0);
        final built = _state(piles, down);
        piles[0] = const [7];
        down[0] = 3;
        expect(built.piles[0], [5, 6]);
        expect(built.down[0], 0);
        // apply relies on this to reuse the piles a move doesn't touch.
        expect(identical(built.piles[0], stock), isTrue);
      },
    );
  });

  // dart test runs with asserts on, which is where hand-built states are made.
  test('the constructor asserts 13 piles and 7 down counts', () {
    final piles = List<List<int>>.filled(13, const []);
    final down = List.filled(7, 0);
    expect(_state(piles, down).piles, hasLength(13));
    final wrongSize = throwsA(isA<AssertionError>());
    expect(() => _state(piles.sublist(1), down), wrongSize);
    expect(() => _state([...piles, const []], down), wrongSize);
    expect(() => _state(piles, down.sublist(1)), wrongSize);
    expect(() => _state(piles, [...down, 0]), wrongSize);
  });

  test('pile numbers match the sheet (§3)', () {
    expect(stockPile, 0);
    expect(wastePile, 1);
    expect(firstFoundationPile, 2);
    expect(firstColumnPile, 6);
    expect(pileCount, 13);
    expect(columnCount, 7);
  });
}
