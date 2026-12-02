import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:plainsimplegames/games/klondike/layout.dart';
import 'package:plainsimplegames_core/games/klondike/options.dart';
import 'package:plainsimplegames_core/games/klondike/state.dart';

import 'harness.dart';

// Sideways boards (look.md §8.1, Landscape): a phone at 844 × 390 with no insets, the same
// phone less typical insets (47 pt cutout or gesture zones at each side, 21 pt at the bottom),
// and a tablet at 1024 × 768.
const _phone = Size(844, 390);
const _phoneInset = Size(844 - 2 * 47, 390 - 21);
const _tablet = Size(1024, 768);

/// The longest column, in pile 12, and eight draw-3 waste cards fanned three wide.
final KlondikeState _tall = () {
  final s = board(
    piles: {
      1: 'Ac 2c 3c 4c 5c 6c 7c 8c',
      12: '2d 3d 4d 5d 6d 7d Ks Qh Js Th 9s 8h 7s 6h 5s 4h 3s 2h As',
    },
    down: {12: 6},
  );
  return KlondikeState(
    piles: s.piles,
    down: s.down,
    draw: DrawCount.three,
    recycles: 0,
    fan: 3,
    moves: 0,
  );
}();

void main() {
  test(
    'a board wider than tall lies sideways; upright ones get no gutters',
    () {
      expect(gutters(_phone), isNotNull);
      expect(gutters(const Size(390, 766)), isNull);
      expect(gutters(const Size(500, 500)), isNull);
    },
  );

  test('the board lies whichever way gives the bigger cards', () {
    // Near square: upright gives about 75 pt cards, sideways only about 61.
    expect(gutters(const Size(900, 880)), isNull);
    expect(gutters(_phone), isNotNull);
    // Too narrow for two gutters: sideways would have no room for cards at all.
    expect(gutters(const Size(330, 300)), isNull);
    expect(layout(_tall, const Size(330, 300)).cardSize.width, greaterThan(0));
  });

  test('844 × 390: about 39 × 55 cards; at least 36 wide with insets', () {
    expect(layout(_tall, _phone).cardSize.width, closeTo(38.8, 0.1));
    expect(layout(_tall, _phoneInset).cardSize.width, greaterThanOrEqualTo(36));
  });

  for (final size in [_phone, _phoneInset, _tablet]) {
    group('$size', () {
      final l = layout(_tall, size);
      final w = l.cardSize.width;
      final h = l.cardSize.height;
      final side = l.slots.sublist(0, firstColumnPile);
      final columns = l.slots.sublist(firstColumnPile);

      test('cards keep their proportion and stay on the board', () {
        expect(h, closeTo(w * cardAspect, 1e-6));
        for (final p in l.cards.values) {
          expect(
            (Offset.zero & size).inflate(1e-6).contains(p.rect.topLeft),
            isTrue,
          );
          expect(p.rect.right, lessThanOrEqualTo(size.width + 1e-6));
          expect(p.rect.bottom, lessThanOrEqualTo(size.height + 1e-6));
        }
      });

      test('stock, waste, then the foundations ♣ ♦ ♥ ♠, top to bottom at the right', () {
        for (final slot in side) {
          expect(slot.left, side.first.left);
          expect(slot.left, greaterThan(columns.last.right));
        }
        for (var i = 1; i < side.length; i++) {
          expect(side[i].top, greaterThan(side[i - 1].bottom));
        }
        final small = side[1].top - side[0].bottom;
        final big = side[2].top - side[1].bottom;
        expect(big, greaterThanOrEqualTo(sideGroupGap));
        expect(
          big,
          greaterThan(2 * small),
          reason: 'two groups, clearly apart',
        );
        for (var f = 3; f < side.length; f++) {
          expect(side[f].top - side[f - 1].bottom, closeTo(small, 1e-6));
        }
      });

      test('the columns use the full height and the longest one fits', () {
        for (final c in columns) {
          expect(c.top, side.first.top);
        }
        expect(
          l.cards[_tall.piles[12].last]!.rect.bottom,
          lessThanOrEqualTo(size.height - sideMargin + 1e-6),
        );
        final col = _tall.piles[12];
        for (var i = 7; i < col.length; i++) {
          final step =
              l.cards[col[i]]!.rect.top - l.cards[col[i - 1]]!.rect.top;
          expect(step, greaterThanOrEqualTo(upOffsetMin * h - 1e-6));
        }
      });

      test(
        'the draw-3 fan steps toward the columns, clear of them and the gutter',
        () {
          final fan = [
            for (final c in _tall.piles[wastePile]) l.cards[c]!.rect,
          ];
          expect(fan.last.left, lessThan(side[wastePile].left));
          expect(fan.last.top, lessThan(side[2].top));
          expect(fan.last.left, greaterThan(columns.last.right));
          expect(
            fan.last.left,
            greaterThanOrEqualTo(gutters(size)!.right.right - 1e-6),
          );
        },
      );

      test('the gutters lie beside the columns, wide enough for a chip', () {
        final (:left, :right) = gutters(size)!;
        expect(left.right, lessThanOrEqualTo(columns.first.left + 1e-6));
        expect(right.left, greaterThanOrEqualTo(columns.last.right - 1e-6));
        expect(right.right, lessThanOrEqualTo(side.first.left + 1e-6));
        for (final g in [left, right]) {
          expect(g.width, greaterThanOrEqualTo(gutterMin - 1e-6));
          expect(g.height, size.height);
        }
      });
    });
  }
}
