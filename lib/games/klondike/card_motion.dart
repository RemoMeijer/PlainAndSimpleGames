import 'dart:math' as math;

import 'package:flutter/animation.dart';
import 'package:plainsimplegames_core/games/klondike/state.dart';

import 'layout.dart';

/// How the cards of one step move (docs/look.md §10): a lift, slide and settle of [length]
/// that rises [lift] pt, a flip that starts [flipAt] into it, and [stagger] between the cards
/// of a run (in a column) or, with [anyPile], of any pile.
final class LegStyle {
  const LegStyle._({
    required this.length,
    required this.lift,
    required this.flipAt,
    required this.stagger,
    this.anyPile = false,
    this.held = false,
  });

  final Duration length;
  final double lift;
  final Duration flipAt;
  final Duration stagger;
  final bool anyPile;

  /// Whether the cards set off already lifted, from a move's 20 % key (§10.1): held up by the
  /// player's finger and let go. A short way doesn't make them a plain slide.
  final bool held;

  /// A move (§10.1); a card it exposes flips with it (§10.2).
  static const move = LegStyle._(
    length: Duration(milliseconds: 190),
    lift: 8,
    flipAt: Duration.zero,
    stagger: Duration(milliseconds: 14),
  );

  /// Cards let go after a drag (docs/games/klondike.md §7) travel and settle from where they
  /// were dropped, held up as [heldPose] draws them: the last 80 % of a [move].
  static const drop = LegStyle._(
    length: Duration(milliseconds: 152),
    lift: 8,
    flipAt: Duration.zero,
    stagger: Duration(milliseconds: 14),
    held: true,
  );

  /// One card of the deal: a higher lift, and the last card of a column flips as it lands
  /// (§10.4).
  static const deal = LegStyle._(
    length: Duration(milliseconds: 300),
    lift: 12,
    flipAt: Duration(milliseconds: 290),
    stagger: Duration.zero,
  );

  /// Every card back onto the stock place before a new deal, face down (§10.4). Its lift and
  /// keyframes are a move's: not given by the sheet.
  static const sweep = LegStyle._(
    length: Duration(milliseconds: 220),
    lift: 8,
    flipAt: Duration.zero,
    stagger: Duration(milliseconds: 3),
    anyPile: true,
  );

  /// How long a card's leg of this style can take, its flip included.
  Duration get span =>
      length > flipAt + flipLength ? length : flipAt + flipLength;
}

/// A flip: 70 ms squeezing to the edge, 110 ms springing open (§10.2).
const flipLength = Duration(milliseconds: 180);
const _flipClose = Duration(milliseconds: 70);

/// A move shorter than this, in sheet points, is a plain slide without a lift (§10.1).
const _shortMove = 10.0;
const _shortLength = Duration(milliseconds: 140);

/// How much bigger a lifted card is drawn: a move's 20 % key (§10.1).
const _liftScale = 1.07;

const _rise = Cubic(.3, 0, .3, 1);
const _travel = Cubic(.45, 0, .2, 1);
const _land = Cubic(.3, 0, .4, 1);
const _open = Cubic(.2, .9, .3, 1.2);

/// How many cards of the run that came onto [pile] in the step from [from] to [to] lie under
/// card [index]: 0 for the bottom card of the run and for every card that was there already.
int runIndex(KlondikeState from, KlondikeState to, int pile, int index) {
  final before = from.piles[pile];
  final after = to.piles[pile];
  var same = 0;
  while (same < before.length &&
      same < after.length &&
      before[same] == after[same]) {
    same++;
  }
  return math.max(0, index - same);
}

/// How long after its step begins card [index] of [pile] sets off in [style].
Duration legDelay(
  LegStyle style,
  KlondikeState from,
  KlondikeState to,
  int pile,
  int index,
) => style.anyPile || isColumn(pile)
    ? style.stagger * runIndex(from, to, pile, index)
    : Duration.zero;

/// How long the step from [from] to [to] takes in [style], its slowest card included.
Duration stepLength(LegStyle style, KlondikeState from, KlondikeState to) {
  var last = Duration.zero;
  for (var pile = 0; pile < pileCount; pile++) {
    final top = to.piles[pile].length - 1;
    if (top < 0) continue;
    final delay = legDelay(style, from, to, pile, top);
    if (delay > last) last = delay;
  }
  return last + style.span;
}

/// One card's way through one step: from [from] to [to], setting off at [start].
final class Leg {
  const Leg(this.start, this.from, this.to, this.style);

  final Duration start;
  final CardPlacement from;
  final CardPlacement to;
  final LegStyle style;

  Duration get end => start + style.span;

  /// This leg setting off from where [previous] has the card at [start], when that is still
  /// under way: a card whose way changes mid-move carries on from where it is drawn.
  Leg after(Leg previous, double point) {
    if (previous.end <= start) return this;
    final pose = legPose(previous, start, point);
    final here = CardPlacement(
      rect: pose.rect,
      faceUp: pose.faceUp,
      pile: from.pile,
      order: from.order,
    );
    return Leg(start, here, to, style);
  }
}

/// Where a card is drawn and how: [rect] with its lift, [scale] around its centre, [flip] its
/// horizontal squeeze, [faceUp] the side shown, [lift] its shadow from resting (0) to lifted
/// (1), [order] its place in its pile, for drawing order, and whether it is [moving].
typedef CardPose = ({
  Rect rect,
  double scale,
  double flip,
  bool faceUp,
  double lift,
  int order,
  bool moving,
});

/// The card at rest at [place].
CardPose restingPose(CardPlacement place) => (
  rect: place.rect,
  scale: 1,
  flip: 1,
  faceUp: place.faceUp,
  lift: 0,
  order: place.order,
  moving: false,
);

/// A card held up by the player's finger, moved [offset] from [place] (sheet §7): in the
/// lifted look of a move's 20 % key, where its [LegStyle.drop] leg sets off once it is let go.
CardPose heldPose(CardPlacement place, Offset offset, double point) => (
  rect: place.rect.shift(offset).translate(0, -LegStyle.drop.lift * point),
  scale: _liftScale,
  flip: 1,
  faceUp: place.faceUp,
  lift: 1,
  order: place.order,
  moving: true,
);

/// The card with [legs], ordered by step, [time] into its group.
CardPose cardPose(List<Leg> legs, Duration time, double point) {
  var current = legs.first;
  for (final leg in legs.skip(1)) {
    if (leg.start > time) break;
    current = leg;
  }
  return legPose(current, time, point);
}

/// The card of [leg] [time] after its step began, on a table where a sheet point is [point].
CardPose legPose(Leg leg, Duration time, double point) {
  final since = time - leg.start;
  final held = leg.style.held;
  if (since >= leg.style.span) return restingPose(leg.to);
  // A held card waits for its turn up in the air, as it was let go.
  if (since <= Duration.zero && !held) return restingPose(leg.from);

  final from = leg.from.rect;
  final to = leg.to.rect;
  final short =
      !held && (to.topLeft - from.topLeft).distance / point < _shortMove;
  var way = 1.0, rise = 0.0, scale = 1.0, lifted = 0.0;
  final part = math.max(0.0, _part(since, leg.style.length));
  final t = held ? .2 + .8 * part : part;
  if (short) {
    way = Curves.easeOut.transform(math.min(1, _part(since, _shortLength)));
  } else if (t < .2) {
    final e = _rise.transform(t / .2);
    (way, rise, scale, lifted) = (.05 * e, e, 1 + (_liftScale - 1) * e, e);
  } else if (t < .8) {
    final e = _travel.transform((t - .2) / .6);
    (way, rise, scale, lifted) = (
      // A held card sets off from where it was let go, not 5 % of the way on.
      held ? e : .05 + .95 * e,
      1 - .65 * e,
      _liftScale - .04 * e,
      1,
    );
  } else if (t < 1) {
    final e = _land.transform((t - .8) / .2);
    (rise, scale, lifted) = (.35 * (1 - e), 1.03 - .03 * e, 1 - e);
  }

  var flip = 1.0;
  var faceUp = leg.to.faceUp;
  if (leg.from.faceUp != leg.to.faceUp) {
    final f = since - leg.style.flipAt;
    if (f < Duration.zero) {
      faceUp = leg.from.faceUp;
    } else if (f < _flipClose) {
      faceUp = leg.from.faceUp;
      flip = 1 - Curves.easeIn.transform(_part(f, _flipClose));
    } else if (f < flipLength) {
      flip = _open.transform(_part(f - _flipClose, flipLength - _flipClose));
    }
  }

  final moved = way > 0 || rise > 0;
  return (
    rect: Rect.lerp(
      from,
      to,
      way,
    )!.translate(0, -rise * leg.style.lift * point),
    scale: scale,
    flip: flip,
    faceUp: faceUp,
    lift: lifted,
    order: moved ? leg.to.order : leg.from.order,
    moving: true,
  );
}

double _part(Duration time, Duration of) =>
    time.inMicroseconds / of.inMicroseconds;

/// The states of a deal of [dealt] by hand (§10.4): all 52 cards face down on the stock
/// place, then one card more in the columns after another, row by row, until [dealt]. Null
/// when [dealt] is no fresh deal.
List<KlondikeState>? dealStates(KlondikeState dealt) {
  for (var c = 0; c < columnCount; c++) {
    final column = dealt.piles[firstColumnPile + c];
    if (column.length != c + 1 || dealt.down[c] != c) return null;
  }
  if (dealt.piles.skip(wastePile).take(5).any((p) => p.isNotEmpty)) {
    return null;
  }
  final order = [
    for (var row = 0; row < columnCount; row++)
      for (var c = row; c < columnCount; c++) (c, row),
  ];
  KlondikeState after(int count) {
    final dealtTo = List.filled(columnCount, 0);
    for (final (c, _) in order.take(count)) {
      dealtTo[c]++;
    }
    return KlondikeState(
      piles: [
        List.unmodifiable([
          ...dealt.piles[stockPile],
          // The next card to deal lies on top.
          for (final (c, row) in order.skip(count).toList().reversed)
            dealt.piles[firstColumnPile + c][row],
        ]),
        for (var p = wastePile; p < firstColumnPile; p++) dealt.piles[p],
        for (var c = 0; c < columnCount; c++)
          List.unmodifiable(dealt.piles[firstColumnPile + c].take(dealtTo[c])),
      ],
      down: [
        for (var c = 0; c < columnCount; c++)
          dealtTo[c] == c + 1 ? c : dealtTo[c],
      ],
      draw: dealt.draw,
      recycles: dealt.recycles,
      fan: dealt.fan,
      moves: dealt.moves,
    );
  }

  return [for (var k = 0; k < order.length; k++) after(k), dealt];
}
