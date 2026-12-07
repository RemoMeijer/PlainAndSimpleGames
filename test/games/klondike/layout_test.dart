import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:plainsimplegames/games/klondike/layout.dart';
import 'package:plainsimplegames_core/games/klondike/options.dart';
import 'package:plainsimplegames_core/games/klondike/rules.dart';
import 'package:plainsimplegames_core/games/klondike/state.dart';

// Upright boards: the screen below the 78 pt top bar (look.md §8.1) of a small phone
// (320 × 568), the sheet's phone (390 × 844), a large phone (430 × 932) and an upright tablet.
// Sideways boards are tested in layout_sideways_test.dart. A test that assumes a deck side
// says so; the left is where look.md §8.1 first drew the stock.
const _sizes = [Size(320, 490), Size(390, 766), Size(430, 854), Size(768, 946)];

const _eps = 1e-6;

KlondikeState _start(DrawCount draw, [int seed = 7]) {
  const rules = KlondikeRules();
  final options = KlondikeOptions(draw: draw);
  return rules.start(options, rules.deal(options, seed));
}

/// A state with [column] (pile 6..12) holding the first [count] cards of the deck, the first
/// [down] of them face down, and every other card in the stock so all 52 exist.
KlondikeState _tall({
  int column = 12,
  int count = 19,
  int down = 6,
  DrawCount draw = DrawCount.one,
}) {
  final all = [for (var i = 0; i < 52; i++) i];
  final piles = List<List<int>>.generate(pileCount, (_) => const []);
  piles[column] = List.unmodifiable(all.sublist(0, count));
  piles[stockPile] = List.unmodifiable(all.sublist(count));
  return KlondikeState(
    piles: piles,
    down: [for (var c = 0; c < columnCount; c++) c + 6 == column ? down : 0],
    draw: draw,
    recycles: 0,
    fan: 0,
    moves: 0,
  );
}

/// A draw-3 state with [wasteCount] cards on the waste and the given [fan].
KlondikeState _waste(int wasteCount, int fan, DrawCount draw) {
  final all = [for (var i = 0; i < 52; i++) i];
  final piles = List<List<int>>.generate(pileCount, (_) => const []);
  piles[wastePile] = List.unmodifiable(all.sublist(0, wasteCount));
  piles[stockPile] = List.unmodifiable(all.sublist(wasteCount));
  return KlondikeState(
    piles: piles,
    down: List.filled(columnCount, 0),
    draw: draw,
    recycles: 0,
    fan: fan,
    moves: 0,
  );
}

bool _inside(Rect r, Size s) =>
    r.left >= -_eps &&
    r.top >= -_eps &&
    r.right <= s.width + _eps &&
    r.bottom <= s.height + _eps;

/// [r] mirrored across the middle of a board [width] wide.
Rect _mirror(Rect r, double width) =>
    Rect.fromLTRB(width - r.right, r.top, width - r.left, r.bottom);

const _left = DeckSide.left;
const _right = DeckSide.right;

/// The x positions of the cards of [pile], bottom → top.
List<double> _xs(KlondikeLayout l, KlondikeState s, int pile) => [
  for (final c in s.piles[pile]) l.cards[c]!.rect.left,
];

void main() {
  group('every size', () {
    for (final size in _sizes) {
      for (final (draw, deck) in [
        for (final draw in DrawCount.values)
          for (final deck in DeckSide.values) (draw, deck),
      ]) {
        final state = _start(draw);
        final name = '$size ${draw.name} ${deck.name}';

        test('$name: all 52 cards placed once, inside', () {
          final l = layout(state, size, deck: deck);
          expect(l.cards.keys.toSet(), {for (var i = 0; i < 52; i++) i});
          for (final p in l.cards.values) {
            expect(_inside(p.rect, size), isTrue, reason: '${p.rect}');
            expect(p.rect.width, closeTo(l.cardSize.width, _eps));
            expect(p.rect.height, closeTo(l.cardSize.height, _eps));
          }
          for (final r in l.slots) {
            expect(_inside(r, size), isTrue, reason: '$r');
          }
          expect(l.slots, hasLength(13));
        });

        test('$name: board is centred, card ratio holds', () {
          final l = layout(state, size, deck: deck);
          final left = l.slots
              .map((r) => r.left)
              .reduce((a, b) => a < b ? a : b);
          final right = l.slots
              .map((r) => r.right)
              .reduce((a, b) => a > b ? a : b);
          expect(left, closeTo(size.width - right, _eps));
          expect(
            l.cardSize.height,
            closeTo(l.cardSize.width * cardAspect, _eps),
          );
        });

        test('$name: face-up flags and stacking order', () {
          final l = layout(state, size, deck: deck);
          for (var pile = 0; pile < pileCount; pile++) {
            final cards = state.piles[pile];
            final down = isColumn(pile)
                ? state.down[pile - firstColumnPile]
                : 0;
            for (var i = 0; i < cards.length; i++) {
              final p = l.cards[cards[i]]!;
              expect(p.pile, pile);
              expect(p.order, i);
              expect(
                p.faceUp,
                pile != stockPile && i >= down,
                reason: 'pile $pile index $i',
              );
            }
          }
        });

        test('$name: dealt columns run down the screen', () {
          final l = layout(state, size, deck: deck);
          for (var c = 0; c < 7; c++) {
            final cards = state.piles[6 + c];
            for (var i = 1; i < cards.length; i++) {
              expect(
                l.cards[cards[i]]!.rect.top,
                greaterThan(l.cards[cards[i - 1]]!.rect.top),
              );
            }
          }
        });
      }

      final state = _start(DrawCount.one);

      test('$size deck on the left: stock, waste, a gap, then the foundations '
          '♣ ♦ ♥ ♠, no overlaps', () {
        final l = layout(state, size, deck: _left);
        final top = [for (var p = 0; p < 6; p++) l.slots[p]];
        for (var i = 0; i < 5; i++) {
          expect(top[i].top, top[0].top);
          expect(top[i].right, lessThan(top[i + 1].left));
        }
        // Stock above column 1, waste above column 2, foundations above columns 4-7.
        expect(l.slots[0].left, l.slots[6].left);
        expect(l.slots[1].left, l.slots[7].left);
        for (var f = 0; f < 4; f++) {
          expect(l.slots[2 + f].left, l.slots[9 + f].left);
        }
        for (var c = 0; c < 7; c++) {
          expect(l.slots[6 + c].top, greaterThan(l.slots[0].bottom));
          if (c > 0) {
            expect(l.slots[6 + c - 1].right, lessThan(l.slots[6 + c].left));
          }
        }
      });

      test('$size deck on the right: the foundations ♣ ♦ ♥ ♠, with draw 3 the '
          'waste in the middle cell, a cell for its fan, the stock; only those two '
          'move', () {
        final l = layout(_start(DrawCount.three), size, deck: _right);
        final top = [
          for (var f = 0; f < 4; f++) l.slots[firstFoundationPile + f],
          l.slots[wastePile],
          l.slots[stockPile],
        ];
        for (var i = 0; i < 5; i++) {
          expect(top[i].top, top[0].top);
          expect(top[i].right, lessThan(top[i + 1].left));
        }
        // Foundations above columns 1-4, waste above column 5, stock above column 7.
        for (var f = 0; f < 4; f++) {
          expect(l.slots[2 + f].left, l.slots[6 + f].left);
        }
        expect(l.slots[wastePile].left, l.slots[10].left);
        expect(l.slots[stockPile].left, l.slots[12].left);
        // The stock is the left deck's mirrored; the columns stay put.
        final other = layout(state, size, deck: _left);
        expect(
          l.slots[stockPile],
          rectMoreOrLessEquals(_mirror(other.slots[stockPile], size.width)),
        );
        expect(l.slots.sublist(firstColumnPile), [
          for (final r in other.slots.sublist(firstColumnPile))
            rectMoreOrLessEquals(r),
        ]);
        expect(l.cardSize, other.cardSize);
      });

      test('$size deck on the right, draw 1: no fan, so the waste lies next '
          'to the stock, the left deck\'s waste mirrored', () {
        final l = layout(state, size, deck: _right);
        final other = layout(state, size, deck: _left);
        expect(l.slots[wastePile].left, closeTo(l.slots[11].left, _eps));
        expect(
          l.slots[wastePile],
          rectMoreOrLessEquals(_mirror(other.slots[wastePile], size.width)),
        );
      });
    }
  });

  group('columns', () {
    for (final size in _sizes) {
      test(
        '$size: a 19-card column fits, face-up offsets at least the minimum',
        () {
          final s = _tall();
          final l = layout(s, size, deck: _right);
          final col = s.piles[12];
          expect(
            l.cards[col.last]!.rect.bottom,
            lessThanOrEqualTo(size.height + _eps),
          );
          final h = l.cardSize.height;
          for (var i = 1; i < col.length; i++) {
            final step =
                l.cards[col[i]]!.rect.top - l.cards[col[i - 1]]!.rect.top;
            final min = (i - 1 < 6 ? downOffset : upOffsetMin) * h;
            expect(step, greaterThanOrEqualTo(min - _eps), reason: 'step $i');
          }
          // Squeezed, but never into the chips' area.
          expect(
            l.cards[col.last]!.rect.bottom,
            lessThanOrEqualTo(size.height - bottomReserve + _eps),
          );
        },
      );
    }

    test('face-down offsets are smaller than face-up ones when unsqueezed', () {
      final s = _tall(count: 6, down: 3);
      final l = layout(s, const Size(412, 915), deck: _right);
      final h = l.cardSize.height;
      double step(int i) =>
          l.cards[s.piles[12][i]]!.rect.top -
          l.cards[s.piles[12][i - 1]]!.rect.top;
      expect(step(1), closeTo(downOffset * h, _eps));
      expect(step(4), closeTo(upOffsetMax * h, _eps));
      expect(step(1), lessThan(step(4)));
    });

    test('a squeeze shrinks only the face-up steps', () {
      final s = _tall();
      final l = layout(s, const Size(390, 560), deck: _right);
      final h = l.cardSize.height;
      double step(int i) =>
          l.cards[s.piles[12][i]]!.rect.top -
          l.cards[s.piles[12][i - 1]]!.rect.top;
      expect(step(1), closeTo(downOffset * h, _eps));
      expect(step(10), lessThan(upOffsetMax * h));
    });

    test('each column squeezes on its own', () {
      final all = [for (var i = 0; i < 52; i++) i];
      final piles = List<List<int>>.generate(pileCount, (_) => const []);
      piles[12] = List.unmodifiable(all.sublist(0, 19));
      piles[6] = List.unmodifiable(all.sublist(19, 22));
      piles[stockPile] = List.unmodifiable(all.sublist(22));
      final s = KlondikeState(
        piles: piles,
        down: [1, 0, 0, 0, 0, 0, 6],
        draw: DrawCount.one,
        recycles: 0,
        fan: 0,
        moves: 0,
      );
      final l = layout(s, const Size(390, 560), deck: _right);
      final h = l.cardSize.height;
      double step(int pile, int i) =>
          l.cards[s.piles[pile][i]]!.rect.top -
          l.cards[s.piles[pile][i - 1]]!.rect.top;
      expect(step(6, 1), closeTo(downOffset * h, _eps));
      expect(step(6, 2), closeTo(upOffsetMax * h, _eps));
      expect(step(12, 10), lessThan(step(6, 2)));
    });

    test('a partial squeeze ends exactly where the chips\' area begins', () {
      // 48 pt cards; the 19-card column needs 570 pt unsqueezed, 555 at the minimum.
      const size = Size(390, 560);
      final s = _tall();
      final l = layout(s, size, deck: _right);
      final h = l.cardSize.height;
      final col = s.piles[12];
      expect(
        l.cards[col.last]!.rect.bottom,
        closeTo(size.height - bottomReserve, _eps),
      );
      for (var i = 1; i < col.length; i++) {
        final step = l.cards[col[i]]!.rect.top - l.cards[col[i - 1]]!.rect.top;
        if (i - 1 < 6) {
          expect(step, closeTo(downOffset * h, _eps));
        } else {
          expect(step, greaterThan(upOffsetMin * h));
          expect(step, lessThan(upOffsetMax * h));
        }
      }
    });

    test('degenerate sizes do not throw and give finite rects', () {
      for (final size in const [Size.zero, Size(500, 0), Size(0, 500)]) {
        final l = layout(_tall(), size, deck: _right);
        for (final p in l.cards.values) {
          expect(p.rect.isFinite, isTrue, reason: '$size');
        }
        for (final r in l.slots) {
          expect(r.isFinite, isTrue, reason: '$size');
        }
      }
    });
  });

  group('waste and foundations', () {
    test('deck on the left: the draw-3 fan shows max(1, fan) cards, the rest sit under '
        'the first', () {
      for (var fan = 0; fan <= 3; fan++) {
        final s = _waste(8, fan, DrawCount.three);
        final l = layout(s, const Size(412, 915), deck: _left);
        final xs = _xs(l, s, wastePile);
        final shown = fan < 1 ? 1 : fan;
        final base = l.slots[wastePile].left;
        expect(
          xs.where((x) => x > base + _eps),
          hasLength(shown - 1),
          reason: 'fan $fan',
        );
        expect(xs.toSet(), hasLength(shown), reason: 'fan $fan distinct x');
        expect(xs.take(8 - shown).toSet(), {base});
        // Fanned cards step right, top card furthest.
        expect(xs, orderedEquals([...xs]..sort()));
        expect(xs.last, greaterThan(base - _eps));
        for (var i = 0; i < 8; i++) {
          final p = l.cards[s.piles[wastePile][i]]!;
          expect(p.faceUp, isTrue);
          expect(p.pile, wastePile);
          expect(p.order, i);
        }
      }
    });

    test('draw-3 fan never shows more cards than the waste has', () {
      final s = _waste(1, 3, DrawCount.three);
      final l = layout(s, const Size(412, 915), deck: _right);
      expect(_xs(l, s, wastePile), [l.slots[wastePile].left]);
    });

    test('deck on the left: the draw-3 fan stays in the screen, right of the '
        'waste slot only', () {
      final s = _waste(8, 3, DrawCount.three);
      for (final size in _sizes) {
        final l = layout(s, size, deck: _left);
        for (final c in s.piles[wastePile]) {
          expect(_inside(l.cards[c]!.rect, size), isTrue);
        }
        expect(
          l.cards[s.piles[wastePile].last]!.rect.right,
          lessThanOrEqualTo(l.slots[2].left + _eps),
        );
      }
    });

    test('deck on the right: the draw-3 fan steps right too, top card '
        'furthest, as many shown as with the deck on the left', () {
      const size = Size(412, 915);
      for (var fan = 0; fan <= 3; fan++) {
        final s = _waste(8, fan, DrawCount.three);
        final xs = _xs(layout(s, size, deck: _right), s, wastePile);
        final base = layout(s, size, deck: _right).slots[wastePile].left;
        expect(
          xs.where((x) => x > base + _eps),
          hasLength(math.max(0, fan - 1)),
        );
        expect(xs, orderedEquals([...xs]..sort()));
      }
    });

    test('deck on the right: the draw-3 fan stays in the screen, right of the '
        'waste slot, clear of the stock', () {
      final s = _waste(8, 3, DrawCount.three);
      for (final size in _sizes) {
        final l = layout(s, size, deck: _right);
        for (final c in s.piles[wastePile]) {
          expect(_inside(l.cards[c]!.rect, size), isTrue);
          expect(
            l.cards[c]!.rect.left,
            greaterThanOrEqualTo(l.slots[wastePile].left - _eps),
          );
        }
        expect(
          l.cards[s.piles[wastePile].last]!.rect.right,
          lessThan(l.slots[stockPile].left),
        );
      }
    });

    test(
      'a fanned card shows its rank whole: the step is past a "10" (0.47 w)',
      () {
        final s = _waste(8, 3, DrawCount.three);
        for (final deck in DeckSide.values) {
          final l = layout(s, const Size(320, 490), deck: deck);
          final xs = _xs(l, s, wastePile);
          expect(xs[7] - xs[6], greaterThanOrEqualTo(0.47 * l.cardSize.width));
        }
      },
    );

    test('draw-1 shows only one position, whatever fan says', () {
      final s = _waste(8, 3, DrawCount.one);
      final l = layout(s, const Size(412, 915), deck: _right);
      expect(_xs(l, s, wastePile).toSet(), {l.slots[wastePile].left});
    });

    test('stock face down at its slot; foundations face up by suit', () {
      final all = [for (var i = 0; i < 52; i++) i];
      final piles = List<List<int>>.generate(pileCount, (_) => const []);
      for (var suit = 0; suit < 4; suit++) {
        piles[2 + suit] = [suit * 13, suit * 13 + 1];
      }
      piles[stockPile] = [
        for (final c in all)
          if (c % 13 > 1) c,
      ];
      final s = KlondikeState(
        piles: piles,
        down: List.filled(columnCount, 0),
        draw: DrawCount.one,
        recycles: 0,
        fan: 0,
        moves: 0,
      );
      final l = layout(s, const Size(412, 915), deck: _right);
      // Piles rise a point per 6 cards (stock) or per 4 (foundations), look.md §8.4.
      final point = l.cardSize.width / 48;
      for (final (i, c) in s.piles[stockPile].indexed) {
        expect(l.cards[c]!.faceUp, isFalse);
        expect(
          l.cards[c]!.rect,
          rectMoreOrLessEquals(
            l.slots[stockPile].shift(Offset(0, -(i ~/ 6) * point)),
          ),
        );
      }
      expect(
        l.cards[s.piles[stockPile].last]!.rect.top,
        closeTo(l.slots[stockPile].top - 7 * point, _eps),
        reason: '44 cards: the top one is the 44th, 7 sixes up',
      );
      for (var suit = 0; suit < 4; suit++) {
        for (var i = 0; i < s.piles[2 + suit].length; i++) {
          final c = s.piles[2 + suit][i];
          expect(l.cards[c]!.order, i);
          expect(l.cards[c]!.faceUp, isTrue);
          expect(l.cards[c]!.rect, l.slots[2 + suit]);
          expect(l.cards[c]!.pile, 2 + suit);
        }
      }
      // Clubs, diamonds, hearts, spades run left to right.
      for (var suit = 0; suit < 3; suit++) {
        expect(l.slots[2 + suit].left, lessThan(l.slots[3 + suit].left));
      }
    });
  });

  group('purity', () {
    test("slots and card size don't depend on the cards", () {
      final a = layout(
        _start(DrawCount.one, 1),
        const Size(412, 915),
        deck: _right,
      );
      final b = layout(
        _start(DrawCount.one, 99),
        const Size(412, 915),
        deck: _right,
      );
      expect(a.cardSize, b.cardSize);
      expect(a.slots, b.slots);
      // The draw moves only the waste, and only with the deck on the right.
      final c = layout(
        _start(DrawCount.three, 99),
        const Size(412, 915),
        deck: _right,
      );
      expect(c.cardSize, a.cardSize);
      for (var pile = 0; pile < pileCount; pile++) {
        if (pile != wastePile) expect(c.slots[pile], a.slots[pile]);
      }
    });

    test('the result is unmodifiable', () {
      final l = layout(
        _start(DrawCount.one),
        const Size(360, 640),
        deck: _right,
      );
      expect(() => l.slots.add(Rect.zero), throwsUnsupportedError);
      expect(() => l.cards.remove(0), throwsUnsupportedError);
    });

    test('a phone is limited by width, a short board by height', () {
      final phone = layout(
        _start(DrawCount.one),
        const Size(360, 640),
        deck: _right,
      );
      final short = layout(
        _start(DrawCount.one),
        const Size(500, 500),
        deck: _right,
      );
      double byWidth(double w) => (w - 2 * sideMargin) / (7 + 6 * gapRatio);
      expect(phone.cardSize.width, closeTo(byWidth(360), _eps));
      expect(short.cardSize.width, lessThan(byWidth(500)));
    });

    test('the top kept for the title bar moves the whole board down', () {
      final s = _start(DrawCount.one);
      final plain = layout(s, const Size(390, 766), deck: _right);
      final kept = layout(s, const Size(390, 844), deck: _right, top: 78);
      expect(kept.cardSize.width, closeTo(plain.cardSize.width, _eps));
      for (var p = 0; p < pileCount; p++) {
        expect(
          kept.slots[p],
          rectMoreOrLessEquals(plain.slots[p].shift(const Offset(0, 78))),
        );
      }
    });
  });
}
