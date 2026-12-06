import 'dart:math' as math;
import 'dart:ui' show Offset, Rect, Size;

import 'package:plainsimplegames_core/games/klondike/options.dart';
import 'package:plainsimplegames_core/games/klondike/state.dart';

// The geometry of docs/look.md §6.1 and §8.1 (given at 390 × 844, where cards are 48 × 68) and
// the overlaps of §8.4. Ratios are relative to the card width or height, so the layout scales.

/// Card height divided by card width: 48 : 68 (look.md §6.1).
const double cardAspect = 68 / 48;

/// Gap between neighbouring cards, as a fraction of the card width (5.7 pt at a 48 pt card).
const double gapRatio = 0.118;

/// The board's side margin, top margin above the top row, and gap between the top row and the
/// columns, in points (look.md §8.1).
const double sideMargin = 10;
const double topMargin = 14;
const double rowGap = 22;

/// The height kept free at the bottom of an upright board for the Undo and Deal again chips
/// (§8.1) when they sit 30 pt from its bottom: columns never reach into it.
const double bottomReserve = 86;

/// How far the next card sits below a face-down one, as a fraction of the card height (10 pt
/// at a 68 pt card). It never shrinks (§8.4).
const double downOffset = 0.147;

/// Like [downOffset], for a face-up card when the column has room (21 pt).
const double upOffsetMax = 0.31;

/// The tightest offset after a face-up card in a squeezed column (20 pt): the corner index ends
/// at 0.279 h (look.md §6.2), so it always stays readable.
const double upOffsetMin = 0.29;

/// Horizontal step between fanned draw-3 waste cards, as a fraction of the card width.
const double fanOffset = 0.25;

/// Stock and waste rise by one point (at a 48 pt card) for every this many cards, the
/// foundations for every [foundationRise] cards (§8.4), so a pile shows its height.
const int stockRise = 6;
const int foundationRise = 4;

/// Sideways only: the gap between the waste and the first foundation, so the two groups read
/// as separate (look.md §8.1, Landscape), and the narrowest gutter beside the columns, room for
/// a chip with a label.
const double sideGroupGap = rowGap;
const double gutterMin = 160;

/// The tallest column the card size must allow for: this many face-down cards...
const int _worstCaseDown = 6;

/// ...under a full king-to-ace run of this many face-up ones.
const int _worstCaseUp = 13;

/// Where one card goes on screen.
final class CardPlacement {
  const CardPlacement({
    required this.rect,
    required this.faceUp,
    required this.pile,
    required this.order,
  });

  final Rect rect;
  final bool faceUp;

  /// The pile the card is in, by pile number.
  final int pile;

  /// Position in its pile, 0 = bottom. Paint cards with a higher order on top.
  final int order;

  /// This card let go at [rect] after a drag.
  CardPlacement at(Rect rect) =>
      CardPlacement(rect: rect, faceUp: faceUp, pile: pile, order: order);
}

/// The side of the top row the stock and the waste lie on; the foundations take the other
/// (docs/look.md §8.1). Sideways, the side column's side.
///
/// If another game needs handedness, this becomes an app-wide "Hand" setting (decided
/// 2026-12-06).
enum DeckSide { left, right }

/// The result of [layout]: every card, every pile slot and the card size. Immutable.
final class KlondikeLayout {
  KlondikeLayout._({
    required this.cardSize,
    required Map<int, CardPlacement> cards,
    required List<Rect> slots,
  }) : cards = Map.unmodifiable(cards),
       slots = List.unmodifiable(slots);

  /// The size of one card, for the screen to draw with.
  final Size cardSize;

  /// Placement of each card by card id: all 52 for a real game (a hand-built state with fewer
  /// cards places only those it has).
  final Map<int, CardPlacement> cards;

  /// The slot of each pile, indexed by pile number (0–12): the outline shown when the pile is
  /// empty and the tap/drop target for its first card.
  final List<Rect> slots;
}

/// The free strips of a sideways board (look.md §8.1, Landscape) left and right of the
/// columns, for the screen's chips and title; null on an upright board. With the [deck] on the
/// left, the left strip lies between the side column's fan room and the columns. Pure, like
/// [layout].
({Rect left, Rect right})? gutters(
  Size size, {
  required DeckSide deck,
  double top = 0,
  double bottom = bottomReserve,
}) => _geometry(size, top, bottom, deck).gutters;

/// Places every card of [state] on a board of [size], with the stock and the waste on the
/// [deck] side and the foundations on the other. Upright, [top] at its top is kept free for the
/// screen's title bar and [bottom] at its bottom for the chips.
///
/// The board lies whichever way gives the bigger cards. Upright: the rows of look.md §8.1,
/// a top row of seven cells over the seven columns. With the deck on the right, the stock is in
/// the last cell and the waste next to it, its draw-3 fan stepping left toward the empty middle
/// cell, and the foundations ♣ ♦ ♥ ♠ fill the first four cells; on the left, the stock is in the
/// first cell, the fan steps right, and the foundations fill the last four, still ♣ ♦ ♥ ♠ from
/// left to right. Sideways (§8.1, Landscape; only ever on a board wider than tall): stock,
/// waste and the foundations in one column at the deck's edge, the draw-3 fan stepping from it
/// toward the seven columns, which use the full height, and a gutter on each side of the
/// columns for the chips and title ([gutters]). The left deck mirrors the right one's side
/// column, fan and gutters across the board's width; the columns keep their order.
///
/// Pure. The geometry (card size, slots) depends only on the sizes and the deck's side, never
/// on an orientation flag (docs/ARCHITECTURE.md §8). The `theme` parameter of §8 is left out
/// until a theme exists (rule of two).
KlondikeLayout layout(
  KlondikeState state,
  Size size, {
  required DeckSide deck,
  double top = 0,
  double bottom = bottomReserve,
}) {
  assert(size.isFinite);
  final (:cardWidth, :slots, :columnBottom, :fan, gutters: _) = _geometry(
    size,
    top,
    bottom,
    deck,
  );
  final cardHeight = cardWidth * cardAspect;
  final point = cardWidth / 48;
  final columnY = slots[firstColumnPile].top;

  final cards = <int, CardPlacement>{};
  void put(int pile, int order, int card, Rect rect, bool faceUp) {
    cards[card] = CardPlacement(
      rect: rect,
      faceUp: faceUp,
      pile: pile,
      order: order,
    );
  }

  for (var pile = 0; pile < pileCount; pile++) {
    final cardsInPile = state.piles[pile];
    final slot = slots[pile];
    if (isColumn(pile)) {
      final down = state.down[pile - firstColumnPile];
      final offsets = _columnOffsets(
        cardsInPile.length,
        down,
        columnBottom - columnY - cardHeight,
        cardHeight,
      );
      var dy = 0.0;
      for (var i = 0; i < cardsInPile.length; i++) {
        put(pile, i, cardsInPile[i], slot.shift(Offset(0, dy)), i >= down);
        dy += offsets[i];
      }
    } else {
      // Cards under the fan sit at the slot; the top `shown` ones step aside, away from the
      // deck's edge: toward the empty top cell upright, toward the columns sideways.
      final shown = pile == wastePile && state.draw == DrawCount.three
          ? math.min(math.max(1, state.fan), cardsInPile.length)
          : 1;
      final fanStart = cardsInPile.length - shown;
      final rise = isFoundation(pile) ? foundationRise : stockRise;
      for (var i = 0; i < cardsInPile.length; i++) {
        final step = math.max(0, i - fanStart);
        put(
          pile,
          i,
          cardsInPile[i],
          slot.shift(
            Offset(fan * step * fanOffset * cardWidth, -(i ~/ rise) * point),
          ),
          pile != stockPile,
        );
      }
    }
  }

  return KlondikeLayout._(
    cardSize: Size(cardWidth, cardHeight),
    cards: cards,
    slots: slots,
  );
}

/// The worst-case column squeezed to its minimum, in card heights.
const double _worstColumn =
    1 + _worstCaseDown * downOffset + (_worstCaseUp - 1) * upOffsetMin;

/// The board's measures; [fan] is the direction the draw-3 fan steps in: 1 right, −1 left.
typedef _Geometry = ({
  double cardWidth,
  List<Rect> slots,
  double columnBottom,
  int fan,
  ({Rect left, Rect right})? gutters,
});

_Geometry _geometry(Size size, double top, double bottom, DeckSide deck) {
  // The card is as wide as the width allows (look.md §6.1), unless the worst-case column,
  // squeezed to its minimum, or the side column would then not fit: then it shrinks instead.
  final upright = math.max(
    0.0,
    math.min(
      (size.width - 2 * sideMargin) /
          (columnCount + (columnCount - 1) * gapRatio),
      (size.height - top - topMargin - rowGap - bottom) /
          ((1 + _worstColumn) * cardAspect),
    ),
  );
  final side = math.max(
    0.0,
    math.min(
      (size.width - 2 * sideMargin - 2 * gutterMin) /
          (columnCount + (columnCount - 1) * gapRatio + 1 + 2 * fanOffset),
      math.min(
        (size.height - 2 * sideMargin - sideGroupGap) /
            (6 * cardAspect + 4 * gapRatio),
        (size.height - 2 * sideMargin) / (_worstColumn * cardAspect),
      ),
    ),
  );
  // Whichever way gives the bigger cards: a near-square board stays upright.
  final sideways = side > upright;
  final w = sideways ? side : upright;
  final h = w * cardAspect;
  final gap = w * gapRatio;
  final columnsWidth = columnCount * w + (columnCount - 1) * gap;
  Rect card(double x, double y) => Rect.fromLTWH(x, y, w, h);
  final right = deck == DeckSide.right;
  // The fan steps away from the deck's edge.
  final fan = right ? -1 : 1;

  if (!sideways) {
    final left = (size.width - columnsWidth) / 2;
    final topRowY = top + topMargin;
    final columnY = topRowY + h + rowGap;
    Rect cell(int column, double y) => card(left + column * (w + gap), y);
    // The top row's cells by pile: the stock in the deck's corner and the waste next to it,
    // the middle cell kept for the fan, the foundations in the other four.
    final (stock, waste, firstFoundation) = right ? (6, 5, 0) : (0, 1, 3);
    return (
      cardWidth: w,
      slots: [
        cell(stock, topRowY),
        cell(waste, topRowY),
        for (var s = 0; s < 4; s++) cell(firstFoundation + s, topRowY),
        for (var c = 0; c < columnCount; c++) cell(c, columnY),
      ],
      columnBottom: size.height - bottom,
      fan: fan,
      gutters: null,
    );
  }

  // The side column stands at the deck's edge, with room for the draw-3 fan on its inner side,
  // toward the columns. The columns are centred in what is left, so both gutters are equally
  // wide; the left deck is the right one mirrored.
  final sideX = right ? size.width - sideMargin - w : sideMargin;
  final fanEdge = right
      ? sideX - 2 * fanOffset * w
      : sideX + w + 2 * fanOffset * w;
  final (roomLeft, roomRight) = right
      ? (sideMargin, fanEdge)
      : (fanEdge, size.width - sideMargin);
  final left = roomLeft + (roomRight - roomLeft - columnsWidth) / 2;
  const y = sideMargin;
  final foundationY = y + 2 * h + gap + sideGroupGap;
  return (
    cardWidth: w,
    slots: [
      card(sideX, y),
      card(sideX, y + h + gap),
      for (var s = 0; s < 4; s++) card(sideX, foundationY + s * (h + gap)),
      for (var c = 0; c < columnCount; c++) card(left + c * (w + gap), y),
    ],
    columnBottom: size.height - sideMargin,
    fan: fan,
    gutters: (
      left: Rect.fromLTRB(right ? 0 : fanEdge, 0, left, size.height),
      right: Rect.fromLTRB(
        left + columnsWidth,
        0,
        right ? fanEdge : size.width,
        size.height,
      ),
    ),
  );
}

/// The vertical step after each of a column's [count] cards. Face-down steps are fixed; the
/// face-up ones are full when the column fits in [room] (the height below the first card for
/// the last card's top), otherwise they shrink evenly so the column ends exactly there, but
/// never below [upOffsetMin]. Each column squeezes on its own.
List<double> _columnOffsets(int count, int down, double room, double height) {
  if (count <= 1 || height <= 0) return List.filled(count, 0.0);
  final downSteps = math.min(down, count - 1);
  final upSteps = count - 1 - downSteps;
  final upRoom = room / height - downSteps * downOffset;
  final up = upSteps == 0
      ? upOffsetMax
      : (upRoom / upSteps).clamp(upOffsetMin, upOffsetMax);
  return [
    for (var i = 0; i < count; i++) (i < down ? downOffset : up) * height,
  ];
}
