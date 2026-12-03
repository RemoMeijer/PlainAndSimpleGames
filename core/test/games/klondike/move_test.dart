import 'package:plainsimplegames_core/games/klondike/move.dart';
import 'package:test/test.dart';

import 'fixtures.dart';

// Frozen forever (docs/ARCHITECTURE.md §9): saves store these codes. The layout is sheet §5's
// `kind | from << 2 | to << 6 | count << 10`, written out as literals here on purpose.
void main() {
  group('decodeMove', () {
    test('every code below 2^14 is null or encodes back to itself', () {
      for (var code = 0; code < 1 << 14; code++) {
        final move = rules.decodeMove(code);
        if (move != null) expect(rules.encodeMove(move), code);
      }
    });

    // Computed from the sheet, not from this code (§5): draw and recycle; the waste's top card
    // onto 4 foundations or 7 columns; a foundation's top card onto 7 columns; from each of the
    // 7 columns its top card onto 4 foundations, or 1–13 cards onto the 6 other columns.
    test('exactly 615 codes are moves', () {
      expect(validMoves, hasLength(2 + 1 * 11 + 4 * 7 + 7 * (4 + 6 * 13)));
    });

    test('the sheet\'s example codes', () {
      expect(rules.decodeMove(1), const KlondikeMove.draw());
      expect(rules.decodeMove(2), const KlondikeMove.recycle());
      final examples = {
        1540: (1, 8, 1), // waste → pile 8
        1176: (6, 2, 1), // pile 6 → ♣ foundation
        3556: (9, 7, 3), // three cards, pile 9 → pile 7
      };
      for (final MapEntry(key: code, value: (from, to, count))
          in examples.entries) {
        final move = rules.decodeMove(code)!;
        expect(move.kind, KlondikeMoveKind.move, reason: '$code');
        expect((move.from, move.to, move.count), (from, to, count));
        expect(move, KlondikeMove.move(from: from, to: to, count: count));
      }
    });

    test('codes below 0 or from 2^14 are null', () {
      final outside = [
        -1, -2, -3, -1540, -(1 << 14), 1540 | -1 << 14, // negative
        1 << 14,
        (1 << 14) | 1,
        (1 << 14) | 2,
        (1 << 14) | 1540,
        (1 << 15) | 1540, //
        1 << 31, (1 << 32) | 1540, 1 << 62, -1 << 63, (1 << 63) - 1,
      ];
      for (final code in outside) {
        expect(rules.decodeMove(code), isNull, reason: '$code');
      }
    });

    test('kind 3 is never a move', () {
      for (var code = 3; code < 1 << 14; code += 4) {
        expect(rules.decodeMove(code), isNull, reason: '$code');
      }
    });

    test('draw and recycle with any other bit set are null', () {
      for (var bit = 2; bit < 14; bit++) {
        expect(
          rules.decodeMove(1 | 1 << bit),
          isNull,
          reason: 'draw, bit $bit',
        );
        expect(rules.decodeMove(2 | 1 << bit), isNull, reason: 'recycle, $bit');
      }
    });

    // Each of these would otherwise be a structurally fine `move`.
    final invalid = <String, (int, int, int)>{
      'from 13': (13, 6, 1),
      'from 15': (15, 6, 1),
      'to 13': (6, 13, 1),
      'to 15': (6, 15, 1),
      'count 0': (7, 6, 0),
      'count 14': (7, 6, 14),
      'count 15': (7, 6, 15),
      'from == to (column)': (6, 6, 1),
      'from == to (waste)': (1, 1, 1),
      'from == to (foundation)': (2, 2, 1),
      'from the stock': (0, 6, 1),
      'onto the stock': (6, 0, 1),
      'onto the waste': (6, 1, 1),
      'waste onto the stock': (1, 0, 1),
      'foundation → foundation': (2, 3, 1),
      'foundation → foundation, the other way': (5, 2, 1),
      'two cards from the waste': (1, 6, 2),
      'two cards from a foundation': (3, 7, 2),
      'two cards onto a foundation': (6, 2, 2),
      '13 cards onto a foundation': (12, 5, 13),
    };
    for (final MapEntry(key: what, value: (from, to, count))
        in invalid.entries) {
      test('null for $what', () {
        final code = move(from, to, count).code;
        expect(code, from << 2 | to << 6 | count << 10);
        expect(rules.decodeMove(code), isNull);
      });
    }

    test('the largest counts and pile numbers that are valid', () {
      expect(rules.decodeMove(move(12, 11, 13).code), move(12, 11, 13));
      expect(rules.decodeMove(move(6, 12, 13).code), move(6, 12, 13));
      expect(rules.decodeMove(move(12, 5).code), move(12, 5));
      expect(rules.decodeMove(move(5, 12).code), move(5, 12));
      expect(rules.decodeMove(move(1, 2).code), move(1, 2));
    });
  });

  group('KlondikeMove', () {
    test('kinds are bits 0–1: move 0, draw 1, recycle 2', () {
      expect(KlondikeMoveKind.values, [
        KlondikeMoveKind.move,
        KlondikeMoveKind.draw,
        KlondikeMoveKind.recycle,
      ]);
      expect(const KlondikeMove.draw().code, 1);
      expect(const KlondikeMove.recycle().code, 2);
      expect(const KlondikeMove.draw().kind, KlondikeMoveKind.draw);
      expect(const KlondikeMove.recycle().kind, KlondikeMoveKind.recycle);
    });

    // dart test runs with asserts on. A wider field would spill into the next one: 17 as `from`
    // would read back as from 1 and to + 1.
    test('the move constructor asserts that each field fits 4 bits', () {
      final tooWide = throwsA(isA<AssertionError>());
      expect(() => move(16, 6), tooWide);
      expect(() => move(6, 16), tooWide);
      expect(() => move(7, 6, 16), tooWide);
      expect(() => move(-1, 6), tooWide);
    });

    test('getters read every valid move back into the same move', () {
      for (final m in validMoves) {
        expect(m.isValid, isTrue);
        switch (m.kind) {
          case KlondikeMoveKind.draw:
            expect(m, const KlondikeMove.draw());
          case KlondikeMoveKind.recycle:
            expect(m, const KlondikeMove.recycle());
          case KlondikeMoveKind.move:
            expect(move(m.from, m.to, m.count), m);
            expect(m.code, m.from * 4 + m.to * 64 + m.count * 1024);
        }
      }
    });

    test('isValid agrees with decodeMove for every code', () {
      for (var code = -4; code < (1 << 14) + 4; code++) {
        expect(cast(code).isValid, rules.decodeMove(code) != null);
      }
    });
  });
}
