import 'dart:math' as math;
import 'dart:ui' show Offset, Rect, Size;

import 'package:plainsimplegames_core/games/klondike/options.dart';
import 'package:plainsimplegames_core/games/klondike/state.dart';

// Starting values for the geometry, to be tuned on the emulator (docs/games/klondike.md §10).
// All ratios are relative to the card width or height, so the layout scales with the screen.

/// Card height divided by card width.
const double cardAspect = 1.4;

/// Gap between neighbouring cards, the board's side margins and the vertical margins, as a
/// fraction of the card width.
const double gapRatio = 0.1;

/// Column offsets, as a fraction of the card height: how far the next card sits below a
/// face-down one when there is room.
const double downOffsetMax = 0.12;

/// Like [downOffsetMax], for a face-up card.
const double upOffsetMax = 0.28;

/// The tightest offset after a face-down card in a squeezed column.
const double downOffsetMin = 0.08;

/// The tightest offset after a face-up card in a squeezed column. A requirement, not a taste:
/// the card face must fit its corner index in the top 0.18 h.
const double upOffsetMin = 0.18;

/// Horizontal step between fanned draw-3 waste cards, as a fraction of the card width.
const double fanOffset = 0.25;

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
}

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

/// Places every card of [state] on a board of [size].
///
/// Pure. The geometry (card size, slots) depends only on [size], never on an orientation flag
/// (ARCHITECTURE.md §8). The `theme` parameter of §8 is left out until a theme exists (rule of two).
KlondikeLayout layout(KlondikeState state, Size size) {
  assert(size.isFinite);
  // Vertical needs, in card widths: top margin, two rows of cards, the row gap, the squeezed
  // worst-case column below its first card, and the bottom margin.
  const minWorstOffsets =
      _worstCaseDown * downOffsetMin + _worstCaseUp * upOffsetMin - upOffsetMin;
  const heightInCards =
      3 * gapRatio + 2 * cardAspect + cardAspect * minWorstOffsets;
  final byWidth = size.width / (columnCount + (columnCount + 1) * gapRatio);
  final byHeight = size.height / heightInCards;
  final cardWidth = math.max(0.0, math.min(byWidth, byHeight));
  final cardHeight = cardWidth * cardAspect;
  final gap = cardWidth * gapRatio;
  final boardWidth = columnCount * cardWidth + (columnCount - 1) * gap;
  final left = (size.width - boardWidth) / 2;
  final topRowY = gap;
  final columnY = topRowY + cardHeight + gap;
  final columnBottom = size.height - gap;

  Rect cell(int column, double y) => Rect.fromLTWH(
    left + column * (cardWidth + gap),
    y,
    cardWidth,
    cardHeight,
  );

  final slots = <Rect>[
    cell(0, topRowY),
    cell(1, topRowY),
    for (var s = 0; s < 4; s++) cell(3 + s, topRowY),
    for (var c = 0; c < columnCount; c++) cell(c, columnY),
  ];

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
      // Cards under the fan sit at the slot; the top `shown` ones step to the right.
      final shown = pile == wastePile && state.draw == DrawCount.three
          ? math.min(math.max(1, state.fan), cardsInPile.length)
          : 1;
      final fanStart = cardsInPile.length - shown;
      for (var i = 0; i < cardsInPile.length; i++) {
        final step = math.max(0, i - fanStart);
        put(
          pile,
          i,
          cardsInPile[i],
          slot.shift(Offset(step * fanOffset * cardWidth, 0)),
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

/// The vertical step after each of a column's [count] cards. Full steps when they fit in
/// [room] (the height below the first card for the last card's top), otherwise every step is
/// interpolated between its minimum and maximum so the column ends exactly at the bottom. Each
/// column squeezes on its own.
List<double> _columnOffsets(int count, int down, double room, double height) {
  if (count <= 1 || height <= 0) return List.filled(count, 0.0);
  double step(double min, double max, double t) =>
      (min + t * (max - min)) * height;
  var minSum = 0.0;
  var maxSum = 0.0;
  for (var i = 0; i < count - 1; i++) {
    minSum += i < down ? downOffsetMin : upOffsetMin;
    maxSum += i < down ? downOffsetMax : upOffsetMax;
  }
  final t = maxSum * height <= room
      ? 1.0
      : ((room / height - minSum) / (maxSum - minSum)).clamp(0.0, 1.0);
  return [
    for (var i = 0; i < count; i++)
      i < down
          ? step(downOffsetMin, downOffsetMax, t)
          : step(upOffsetMin, upOffsetMax, t),
  ];
}
