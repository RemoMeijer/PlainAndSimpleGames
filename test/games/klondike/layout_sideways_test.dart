import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:plainsimplegames/games/klondike/layout.dart';
import 'package:plainsimplegames_core/games/klondike/options.dart';
import 'package:plainsimplegames_core/games/klondike/state.dart';

import 'harness.dart';

// Sideways boards (look.md §8.1, Landscape): a phone at 844 × 390 with no insets, the same
// phone less typical insets (47 pt cutout or gesture zones at each side, 21 pt at the bottom),
// and a 16:10 tablet at 1280 × 800 (a 4:3 one lies upright). The deck is on the right, as the sheet draws it, unless a test
// says otherwise.
const _phone = Size(844, 390);
const _phoneInset = Size(844 - 2 * 47, 390 - 21);
const _tablet = Size(1280, 800);

const _right = DeckSide.right;
const _left = DeckSide.left;

/// [r] mirrored across the middle of a board [width] wide.
Rect _mirror(Rect r, double width) =>
    Rect.fromLTRB(width - r.right, r.top, width - r.left, r.bottom);

/// The longest column, in pile 12, and eight draw-3 waste cards fanned three wide.
final KlondikeState _tall = _withColumn(
  '2d 3d 4d 5d 6d 7d Ks Qh Js Th 9s 8h 7s 6h 5s 4h 3s 2h As',
);

/// Pile 12 as [column] over six face-down cards, and eight draw-3 waste cards fanned three wide.
KlondikeState _withColumn(String column) {
  final s = board(
    piles: {1: 'Ac 2c 3c 4c 5c 6c 7c 8c', 12: column},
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
}

/// The steps between the cards of pile 12 in [l], top to bottom.
List<double> _steps(KlondikeLayout l, KlondikeState s) => [
  for (var i = 1; i < s.piles[12].length; i++)
    l.cards[s.piles[12][i]]!.rect.top - l.cards[s.piles[12][i - 1]]!.rect.top,
];

void main() {
  test('a board wider than tall lies sideways; upright ones get no rails', () {
    expect(sidewaysRails(_phone, deck: _right), isNotNull);
    expect(sidewaysRails(const Size(390, 766), deck: _right), isNull);
    expect(sidewaysRails(const Size(500, 500), deck: _right), isNull);
  });

  test('the board lies whichever way gives the bigger cards', () {
    // Near square: upright gives about 84 pt cards, sideways only about 70.
    expect(sidewaysRails(const Size(900, 880), deck: _right), isNull);
    expect(sidewaysRails(_phone, deck: _right), isNotNull);
    // Too narrow for two rails and nine cards: upright still has room.
    expect(sidewaysRails(const Size(330, 300), deck: _right), isNull);
    expect(
      layout(_tall, const Size(330, 300), deck: _right).cardSize.width,
      greaterThan(0),
    );
  });

  test('844 × 390: cards about 52 wide, 46 with insets, where the rails hold '
      'stock and waste', () {
    expect(
      layout(_tall, _phone, deck: _right).cardSize.width,
      closeTo(52.4, 0.1),
    );
    expect(
      layout(_tall, _phoneInset, deck: _right).cardSize.width,
      closeTo(46.2, 0.1),
    );
  });

  test('rails wider than stock and waste need, for labelled chips, take '
      'their width from the cards', () {
    final narrow = layout(_tall, _phone, deck: _right);
    final wide = layout(_tall, _phone, deck: _right, rail: 200);
    final rails = sidewaysRails(_phone, deck: _right, rail: 200)!;
    expect(rails.left.width, 200);
    expect(rails.right.left, _phone.width - 200);
    expect(wide.cardSize.width, lessThan(narrow.cardSize.width));
    for (final c in [...wide.slots.sublist(firstColumnPile), wide.slots[2]]) {
      expect(c.left, greaterThanOrEqualTo(200 - 1e-6));
      expect(c.right, lessThanOrEqualTo(_phone.width - 200 + 1e-6));
    }
  });

  test('a 4:3 tablet lies upright: its cards are bigger so', () {
    expect(sidewaysRails(const Size(1024, 768), deck: _right), isNull);
  });

  for (final size in [_phone, _phoneInset, _tablet]) {
    group('$size', () {
      final l = layout(_tall, size, deck: _right);
      final w = l.cardSize.width;
      final h = l.cardSize.height;
      final stock = l.slots[stockPile];
      final waste = l.slots[wastePile];
      final foundations = [
        for (var f = 0; f < 4; f++) l.slots[firstFoundationPile + f],
      ];
      final columns = l.slots.sublist(firstColumnPile);
      final rails = sidewaysRails(size, deck: _right)!;
      final railW = rails.left.width;

      test('cards keep their proportion; foundations and columns lie between '
          'the rails, stock and waste in the right one', () {
        expect(h, closeTo(w * cardAspect, 1e-6));
        for (final c in [...foundations, ...columns]) {
          expect(c.left, greaterThanOrEqualTo(railW - 1e-6));
          expect(c.right, lessThanOrEqualTo(size.width - railW + 1e-6));
        }
        for (final p in l.cards.values) {
          expect(p.rect.left, greaterThanOrEqualTo(-1e-6));
          expect(p.rect.right, lessThanOrEqualTo(size.width + 1e-6));
          expect(p.rect.top, greaterThanOrEqualTo(-1e-6));
          expect(p.rect.bottom, lessThanOrEqualTo(size.height + 1e-6));
        }
        expect(
          waste.left,
          greaterThanOrEqualTo(size.width - railW + railPad - 1e-6),
        );
      });

      test(
        'the foundations ♣ ♦ ♥ ♠ stand top to bottom, a quarter card left of '
        'the columns',
        () {
          expect(foundations.first.top, sideMargin);
          for (var f = 1; f < 4; f++) {
            expect(foundations[f].left, foundations.first.left);
            expect(
              foundations[f].top - foundations[f - 1].bottom,
              closeTo(w * gapRatio, 1e-6),
            );
          }
          expect(
            columns.first.left - foundations.first.right,
            closeTo(0.25 * w, 1e-6),
          );
        },
      );

      test('the stock lies in the bottom right corner, the waste left of it '
          'on the same line', () {
        expect(stock.bottom, closeTo(size.height - railPad, 1e-6));
        expect(stock.right, closeTo(size.width - railPad, 1e-6));
        expect(waste.top, stock.top);
        expect(waste.right, lessThan(stock.left));
      });

      test('foundations and columns sit centred between the rails', () {
        expect(
          foundations.first.left - rails.left.right,
          closeTo(size.width - railW - columns.last.right, 1e-6),
        );
      });

      test('the columns use the full height and the longest one fits', () {
        for (final c in columns) {
          expect(c.top, sideMargin);
        }
        expect(
          l.cards[_tall.piles[12].last]!.rect.bottom,
          lessThanOrEqualTo(size.height - sideMargin + 1e-6),
        );
        final steps = _steps(l, _tall);
        for (var i = 0; i < steps.length; i++) {
          expect(
            steps[i],
            greaterThanOrEqualTo(
              (i < 6 ? downOffsetMin : upOffsetMin) * h - 1e-6,
            ),
            reason: 'step $i',
          );
        }
      });

      test('the draw-3 fan steps right toward the stock, clear of it', () {
        final fan = [for (final c in _tall.piles[wastePile]) l.cards[c]!.rect];
        final xs = [for (final c in fan) c.left];
        expect(xs, orderedEquals([...xs]..sort()));
        expect(fan.last.left, greaterThan(waste.left));
        expect(fan.last.right, lessThan(stock.left));
        expect(fan.first.left, greaterThan(columns.last.right));
      });

      test('with draw 1 the waste lies a card gap from the stock: no fan, so '
          'no room for one', () {
        final one = KlondikeState(
          piles: _tall.piles,
          down: _tall.down,
          draw: DrawCount.one,
          recycles: 0,
          fan: 0,
          moves: 0,
        );
        for (final deck in DeckSide.values) {
          final d = layout(one, size, deck: deck);
          final st = d.slots[stockPile], wa = d.slots[wastePile];
          final apart = deck == _right
              ? st.left - wa.right
              : wa.left - st.right;
          expect(apart, closeTo(w * gapRatio, 1e-6), reason: deck.name);
          expect(wa.top, st.top);
        }
        expect(layout(one, size, deck: _right).cardSize, l.cardSize);
      });

      test('the rails are equally wide; the right one ends above stock and '
          'waste', () {
        expect(rails.left, Rect.fromLTWH(0, 0, railW, size.height));
        expect(railW, greaterThanOrEqualTo(railWidth));
        expect(
          rails.right,
          Rect.fromLTRB(size.width - railW, 0, size.width, stock.top),
        );
      });
    });
  }

  group('a column too long for the board', () {
    // Six face-down cards under twelve face-up ones: too long for full steps at 844 × 390.
    final s = _withColumn(
      '2d 3d 4d 5d 6d 7d Ks Qh Js Th 9s 8h 7s 6h 5s 4h 3s 2h',
    );

    test('sideways it squeezes its face-down steps first', () {
      final l = layout(s, _phone, deck: _right);
      final h = l.cardSize.height;
      final steps = _steps(l, s);
      for (final step in steps.sublist(0, 6)) {
        expect(step, lessThan(downOffset * h));
        expect(step, greaterThanOrEqualTo(downOffsetMin * h - 1e-6));
      }
      for (final step in steps.sublist(6)) {
        expect(step, closeTo(upOffsetMax * h, 1e-6));
      }
      expect(
        l.cards[s.piles[12].last]!.rect.bottom,
        closeTo(_phone.height - sideMargin, 1e-6),
      );
    });

    test('upright its face-down steps keep their size', () {
      const upright = Size(390, 520);
      final l = layout(s, upright, deck: _right);
      expect(sidewaysRails(upright, deck: _right), isNull);
      for (final step in _steps(l, s).sublist(0, 6)) {
        expect(step, closeTo(downOffset * l.cardSize.height, 1e-6));
      }
    });
  });

  for (final size in [_phone, _phoneInset, _tablet]) {
    group('$size, deck on the left', () {
      final l = layout(_tall, size, deck: _left);
      final r = layout(_tall, size, deck: _right);
      final columns = l.slots.sublist(firstColumnPile);

      test('lies the way the right deck does, with the same cards', () {
        expect(l.cardSize, r.cardSize);
        expect(sidewaysRails(size, deck: _left), isNotNull);
        expect(sidewaysRails(const Size(390, 766), deck: _left), isNull);
      });

      test('stock, waste and the foundations swap sides; the stock and the '
          'foundations are the right deck\'s mirrored', () {
        for (final pile in [stockPile, for (var f = 0; f < 4; f++) 2 + f]) {
          expect(
            l.slots[pile],
            rectMoreOrLessEquals(_mirror(r.slots[pile], size.width)),
            reason: 'pile $pile',
          );
        }
        expect(l.slots[stockPile].left, railPad);
        expect(l.slots[wastePile].top, l.slots[stockPile].top);
        expect(
          l.slots[firstFoundationPile].left,
          greaterThan(columns.last.right),
        );
        // The fan still steps right: toward the columns, clear of them.
        final fan = [for (final c in _tall.piles[wastePile]) l.cards[c]!.rect];
        expect(fan.last.left, greaterThan(l.slots[wastePile].left));
        expect(fan.last.right, lessThan(columns.first.left));
        expect(l.slots[wastePile].left, greaterThan(l.slots[stockPile].right));
      });

      test('the columns keep their order and spacing, mirrored as a block', () {
        final other = r.slots.sublist(firstColumnPile);
        for (var c = 0; c < columns.length; c++) {
          expect(
            columns[c].left - columns.first.left,
            closeTo(other[c].left - other.first.left, 1e-6),
          );
        }
        expect(
          columns.first.left,
          closeTo(size.width - other.last.right, 1e-6),
        );
        expect(
          l.cards[_tall.piles[12].last]!.rect.bottom,
          lessThanOrEqualTo(size.height - sideMargin + 1e-6),
        );
      });

      test('the rails swap: the left one ends above stock and waste', () {
        final rails = sidewaysRails(size, deck: _left)!;
        final other = sidewaysRails(size, deck: _right)!;
        expect(
          rails.left,
          rectMoreOrLessEquals(_mirror(other.right, size.width)),
        );
        expect(
          rails.right,
          rectMoreOrLessEquals(_mirror(other.left, size.width)),
        );
      });
    });
  }
}
