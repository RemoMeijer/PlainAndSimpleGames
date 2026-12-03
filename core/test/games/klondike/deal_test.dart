import 'dart:convert';

import 'package:plainsimplegames_core/games/klondike/options.dart';
import 'package:plainsimplegames_core/games/klondike/rules.dart';
import 'package:test/test.dart';

const _rules = KlondikeRules();
const _draw1 = KlondikeOptions(draw: DrawCount.one);
const _draw3 = KlondikeOptions(draw: DrawCount.three);

// Frozen forever (docs/ARCHITECTURE.md §9, "Stable forever"): "Deal #N" is the seed N, and players
// replay deals by number, so each number must always give these exact cards. A failing vector
// means every deal number now gives a different deal: fix the code, never the vector. The deal
// is `[0..51]` shuffled by `Rng(seed)` (sheet §4); `Rng` itself is anchored to PCG's published
// output in test/engine/rng_test.dart.
const _deals = {
  0: [
    25, 8, 30, 1, 9, 34, 32, 20, 4, 48, 45, 26, 5, 39, 29, 13, 42, 40, //
    0, 50, 12, 22, 46, 49, 16, 19, 7, 21, 15, 11, 35, 33, 36, 2, 3, 17,
    6, 28, 37, 10, 18, 24, 27, 51, 31, 38, 47, 43, 41, 44, 14, 23,
  ],
  42: [
    4, 15, 13, 5, 3, 20, 22, 8, 51, 49, 47, 26, 50, 28, 31, 33, 42, 40, //
    38, 34, 21, 37, 35, 12, 10, 41, 7, 44, 17, 1, 45, 16, 9, 36, 23, 6,
    0, 29, 19, 48, 25, 18, 32, 2, 46, 11, 30, 43, 14, 24, 39, 27,
  ],
  4711: [
    48, 0, 26, 36, 7, 27, 50, 16, 24, 51, 23, 4, 15, 17, 25, 44, 22, 31, //
    12, 45, 18, 14, 38, 30, 29, 37, 28, 9, 1, 40, 2, 3, 35, 46, 19, 8,
    49, 33, 13, 39, 43, 32, 21, 5, 20, 42, 10, 41, 11, 34, 47, 6,
  ],
};

List<Object?> _identity() => List.generate(52, (i) => i);

/// The identity deal with position [at] replaced by [value].
List<Object?> _identityWith(int at, Object? value) => _identity()..[at] = value;

void main() {
  group('deal', () {
    for (final MapEntry(key: seed, value: cards) in _deals.entries) {
      test('seed $seed gives its frozen permutation', () {
        expect(_rules.deal(_draw1, seed).cards, cards);
      });
    }

    test('the draw option does not change the deal', () {
      for (final seed in [..._deals.keys, 1, 0xFFFFFFFF]) {
        expect(
          _rules.deal(_draw3, seed).cards,
          _rules.deal(_draw1, seed).cards,
          reason: 'seed $seed',
        );
      }
    });

    test('is unmodifiable', () {
      final cards = _rules.deal(_draw1, 42).cards;
      expect(() => cards[0] = 1, throwsUnsupportedError);
      expect(() => cards.add(1), throwsUnsupportedError);
      expect(cards, _deals[42]);
    });
  });

  group('encodeDeal and decodeDeal', () {
    test('encodeDeal gives the 52 card numbers in deal order', () {
      expect(_rules.encodeDeal(_rules.deal(_draw1, 4711)), _deals[4711]);
    });

    test('a deal survives a JSON round trip', () {
      for (final seed in _deals.keys) {
        final deal = _rules.deal(_draw1, seed);
        final json = jsonDecode(jsonEncode(_rules.encodeDeal(deal)));
        expect(_rules.decodeDeal(json).cards, deal.cards, reason: 'seed $seed');
      }
    });

    test('decodeDeal accepts any permutation, the identity included', () {
      expect(_rules.decodeDeal(_identity()).cards, _identity());
      final reversed = _identity().reversed.toList();
      expect(_rules.decodeDeal(reversed).cards, reversed);
    });

    test('the decoded deal is a copy, unmodifiable', () {
      final json = _identity();
      final deal = _rules.decodeDeal(json);
      json[0] = 1;
      json[1] = 0;
      expect(deal.cards, _identity());
      expect(() => deal.cards[0] = 1, throwsUnsupportedError);
    });

    final bad = <String, Object?>{
      'null': null,
      'an int': 52,
      'a string': '0,1,2',
      'a map': {'deal': _identity()},
      'a set of the 52 cards': _identity().toSet(),
      'an empty list': <Object?>[],
      '51 cards': _identity()..removeLast(),
      '53 cards': _identity()..add(0),
      '53 cards, an extra 52': _identity()..add(52),
      'a duplicate card': _identityWith(51, 0),
      'a card below 0': _identityWith(0, -1),
      'a card above 51': _identityWith(0, 52),
      'a huge card': _identityWith(0, 1 << 40),
      'a double 0.5': _identityWith(0, 0.5),
      'a string card': _identityWith(0, '0'),
      'a null card': _identityWith(0, null),
      'a bool card': _identityWith(0, false),
      'a nested list': _identityWith(0, [0]),
    };
    for (final MapEntry(key: what, value: json) in bad.entries) {
      test('decodeDeal throws FormatException for $what', () {
        expect(() => _rules.decodeDeal(json), throwsFormatException);
      });
    }

    test('decodeDeal refuses a decoded JSON number with a fraction', () {
      final text = jsonEncode(_identity()).replaceFirst('[0,', '[0.0,');
      expect(text, startsWith('[0.0,1,'));
      expect(() => _rules.decodeDeal(jsonDecode(text)), throwsFormatException);
    });
  });
}
