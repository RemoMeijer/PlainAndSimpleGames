import 'dart:math' as math;
import 'dart:ui' show Offset, Rect, Size;

import 'package:plainsimplegames_core/games/klondike/options.dart';
import 'package:plainsimplegames_core/games/klondike/state.dart';

import '../../session/game_frame.dart';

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
const double bottomReserve = GameFrame.bottomReserve;

/// How far the next card sits below a face-down one, as a fraction of the card height (10 pt
/// at a 68 pt card). Upright it never shrinks (§8.4); sideways see [downOffsetMin].
const double downOffset = 0.147;

/// Sideways only: how far the face-down steps of a column too long for the board may shrink
/// (4 pt at a 77 pt card), before its face-up ones do (look.md §8.1, Landscape).
const double downOffsetMin = 0.05;

/// Like [downOffset], for a face-up card when the column has room (21 pt).
const double upOffsetMax = 0.31;

/// The tightest offset after a face-up card in a squeezed column (20 pt): the corner index ends
/// at 0.279 h (look.md §6.2), so it always stays readable.
const double upOffsetMin = 0.29;

/// Horizontal step between fanned draw-3 waste cards, as a fraction of the card width. The fan
/// always steps right, so a card under the top one shows its rank, in its colour's ink, whole:
/// a "10" ends at 0.47 w (look.md §6.2, §8.4).
const double fanOffset = 0.5;

/// Stock and waste rise by one point (at a 48 pt card) for every this many cards, the
/// foundations for every [foundationRise] cards (§8.4), so a pile shows its height.
const int stockRise = 6;
const int foundationRise = 4;

/// Sideways only: the narrowest rail at each edge (look.md §8.1, Landscape), room for a square
/// 44 pt chip with its edge strip and shadow. The screen widens the rails for labelled chips.
const double railWidth = GameFrame.minRail;

/// Sideways only: how far chips, the title, stock and waste keep from a rail's edges and from
/// each other, room for an edge strip and a shadow.
const double railPad = GameFrame.railPad;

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
/// (docs/look.md §8.1). Sideways, the side of the stock and waste column.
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

/// Where a sideways board (look.md §8.1, Landscape) keeps room for the screen's chips and
/// title: a rail at each edge, [rail] wide; null on an upright board. Pure, like [layout].
Rails? sidewaysRails(
  Size size, {
  required DeckSide deck,
  double top = 0,
  double bottom = bottomReserve,
  double rail = railWidth,
}) => _geometry(size, top, bottom, deck, rail).rails;

/// The room for chips in the rails at the left and right edge of a sideways board, in board
/// coordinates: the deck's rail ends above its stock and waste.
typedef Rails = ({Rect left, Rect right});

/// Places every card of [state] on a board of [size], with the stock and the waste on the
/// [deck] side and the foundations on the other. Upright, [top] at its top is kept free for the
/// screen's title bar and [bottom] at its bottom for the chips; sideways a rail at least [rail]
/// wide at each edge.
///
/// The board lies whichever way gives the bigger cards. Upright: the rows of look.md §8.1,
/// a top row of seven cells over the seven columns. With the deck on the right, the stock is in
/// the last cell, the waste in the middle cell, its draw-3 fan stepping right toward the stock
/// (with draw 1, no fan: the waste next to the stock),
/// and the foundations ♣ ♦ ♥ ♠ fill the first four cells; on the left, the stock is in the
/// first cell, the waste next to it, the fan steps right into the empty cell, and the
/// foundations fill the last four, still ♣ ♦ ♥ ♠ from left to right. Sideways (§8.1, Landscape;
/// only ever on a board wider than tall): a rail at each edge for the chips
/// ([sidewaysRails]); stock and waste side by side at the bottom of the deck's rail, the stock
/// in the corner, the waste a fan's room inward of it (with the deck on the right and draw 1,
/// right beside it); between the rails the foundations in one column on the other side and the
/// seven columns using the full height. The fan always steps right. The columns keep their
/// order. A column too long for the board squeezes its face-down steps first.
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
  double rail = railWidth,
}) {
  assert(size.isFinite);
  final (:cardWidth, slots: placed, :columnBottom, :rails) = _geometry(
    size,
    top,
    bottom,
    deck,
    rail,
  );
  // Draw 1 has no fan: with the deck on the right the waste lies a card gap from the stock, as
  // it does with the deck on the left, rather than across the fan's empty room (PO).
  final slots = state.draw == DrawCount.one && deck == DeckSide.right
      ? ([...placed]
          ..[wastePile] = placed[stockPile].shift(
            Offset(-cardWidth * (1 + gapRatio), 0),
          ))
      : placed;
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
        rails == null ? downOffset : downOffsetMin,
      );
      var dy = 0.0;
      for (var i = 0; i < cardsInPile.length; i++) {
        put(pile, i, cardsInPile[i], slot.shift(Offset(0, dy)), i >= down);
        dy += offsets[i];
      }
    } else {
      // Cards under the fan sit at the slot; the top `shown` ones step right.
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
            Offset(step * fanOffset * cardWidth, -(i ~/ rise) * point),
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

/// The worst-case column squeezed to its minimum, in card heights: upright, where face-down
/// steps never shrink, and sideways, where they give way first.
const double _worstColumn =
    1 + _worstCaseDown * downOffset + (_worstCaseUp - 1) * upOffsetMin;
const double _worstColumnSideways =
    1 + _worstCaseDown * downOffsetMin + (_worstCaseUp - 1) * upOffsetMin;

/// Sideways, how far the foundations stand from the seven columns, in card widths: apart
/// enough to read as their own group.
const double _foundationGap = 0.25;

/// Sideways, the width of stock, waste and the draw-3 fan side by side, in card widths.
const double _deckRow = 3 + gapRatio;

typedef _Geometry = ({
  double cardWidth,
  List<Rect> slots,
  double columnBottom,
  Rails? rails,
});

_Geometry _geometry(
  Size size,
  double top,
  double bottom,
  DeckSide deck,
  double rail,
) {
  // The card is as wide as the width allows (look.md §6.1), unless the worst-case column,
  // squeezed to its minimum, or the foundations sideways would then not fit: then it shrinks.
  final upright = math.max(
    0.0,
    math.min(
      (size.width - 2 * sideMargin) /
          (columnCount + (columnCount - 1) * gapRatio),
      (size.height - top - topMargin - rowGap - bottom) /
          ((1 + _worstColumn) * cardAspect),
    ),
  );
  // Sideways the rails are as wide as the chips need ([rail]) or as stock, waste and fan need,
  // whichever is more: both bounds hold.
  const between =
      columnCount + (columnCount - 1) * gapRatio + 1 + _foundationGap;
  final side = math.max(
    0.0,
    math.min(
      math.min(
        (size.width - 2 * rail) / between,
        (size.width - 4 * railPad) / (between + 2 * _deckRow),
      ),
      math.min(
        (size.height - 2 * sideMargin) / (4 * cardAspect + 3 * gapRatio),
        (size.height - 2 * sideMargin) / (_worstColumnSideways * cardAspect),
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

  if (!sideways) {
    final left = (size.width - columnsWidth) / 2;
    final topRowY = top + topMargin;
    final columnY = topRowY + h + rowGap;
    Rect cell(int column, double y) => card(left + column * (w + gap), y);
    // The top row's cells by pile: the stock in the deck's corner, the waste with the cell
    // right of it for its fan, the foundations in the other four.
    final (stock, waste, firstFoundation) = right ? (6, 4, 0) : (0, 1, 3);
    return (
      cardWidth: w,
      slots: [
        cell(stock, topRowY),
        cell(waste, topRowY),
        for (var s = 0; s < 4; s++) cell(firstFoundation + s, topRowY),
        for (var c = 0; c < columnCount; c++) cell(c, columnY),
      ],
      columnBottom: size.height - bottom,
      rails: null,
    );
  }

  // The rails, then between them, centred, the foundations a gap from the seven columns.
  // Stock and waste lie side by side at the bottom of the deck's rail, the stock in its corner
  // under the thumb, the fan stepping right: toward the stock with the deck on the right,
  // toward the columns with it on the left.
  final railW = math.max(rail, _deckRow * w + 2 * railPad);
  final fGap = _foundationGap * w;
  final start =
      railW + (size.width - 2 * railW - (columnsWidth + w + fGap)) / 2;
  final (columnsLeft, foundationX) = right
      ? (start + w + fGap, start)
      : (start, start + columnsWidth + fGap);
  final stockY = size.height - railPad - h;
  final (stockX, wasteX) = right
      ? (size.width - railPad - w, size.width - railPad - _deckRow * w)
      : (railPad, railPad + w + gap);
  const y = sideMargin;
  final left = Rect.fromLTWH(0, 0, railW, size.height);
  final rightRail = Rect.fromLTWH(size.width - railW, 0, railW, size.height);
  Rect aboveDeck(Rect r) => Rect.fromLTRB(r.left, r.top, r.right, stockY);
  return (
    cardWidth: w,
    slots: [
      card(stockX, stockY),
      card(wasteX, stockY),
      for (var s = 0; s < 4; s++) card(foundationX, y + s * (h + gap)),
      for (var c = 0; c < columnCount; c++)
        card(columnsLeft + c * (w + gap), y),
    ],
    columnBottom: size.height - sideMargin,
    rails: (
      left: right ? left : aboveDeck(left),
      right: right ? aboveDeck(rightRail) : rightRail,
    ),
  );
}

/// The vertical step after each of a column's [count] cards. When the column fits in [room]
/// (the height below the first card for the last card's top) every step is full. Otherwise its
/// face-down steps shrink first, evenly and down to [downMin] (sideways; upright [downMin] is
/// [downOffset], so they keep their size), then the face-up ones, evenly and never below
/// [upOffsetMin]. Each column squeezes on its own.
List<double> _columnOffsets(
  int count,
  int down,
  double room,
  double height,
  double downMin,
) {
  if (count <= 1 || height <= 0) return List.filled(count, 0.0);
  final downSteps = math.min(down, count - 1);
  final upSteps = count - 1 - downSteps;
  final fits = room / height;
  final downStep = downSteps == 0
      ? downOffset
      : ((fits - upSteps * upOffsetMax) / downSteps).clamp(downMin, downOffset);
  final up = upSteps == 0
      ? upOffsetMax
      : ((fits - downSteps * downStep) / upSteps).clamp(
          upOffsetMin,
          upOffsetMax,
        );
  return [for (var i = 0; i < count; i++) (i < down ? downStep : up) * height];
}
