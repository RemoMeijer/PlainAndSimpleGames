import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:plainsimplegames/games/klondike/card_motion.dart';
import 'package:plainsimplegames/games/klondike/drag.dart';
import 'package:plainsimplegames/games/klondike/layout.dart';
import 'package:plainsimplegames_core/games/klondike/state.dart';

import 'harness.dart';

const _ms = Duration(milliseconds: 1);

CardPlacement _at(double x, {bool up = true, int order = 0}) => CardPlacement(
  rect: Rect.fromLTWH(x, 100, 48, 68),
  faceUp: up,
  pile: firstColumnPile,
  order: order,
);

/// A leg 200 pt to the right, starting 10 ms into its group, on a table of sheet points.
Leg _leg(LegStyle style, {bool flips = false}) =>
    Leg(_ms * 10, _at(0, up: !flips), _at(200), style);

CardPose _pose(Leg leg, int ms) => legPose(leg, _ms * (10 + ms), 1);

void main() {
  group('a move (look.md §10.1)', () {
    final leg = _leg(LegStyle.move);

    test('rests where it starts until it sets off', () {
      expect(legPose(leg, Duration.zero, 1), restingPose(leg.from));
      expect(_pose(leg, 0), restingPose(leg.from));
    });

    test('at 20 %: 5 % of the way, up 8 pt, scale 1.07, lifted', () {
      final pose = _pose(leg, 38);
      expect(pose.rect.left, closeTo(10, 1e-6));
      expect(pose.rect.top, closeTo(100 - 8, 1e-6));
      expect(pose.scale, closeTo(1.07, 1e-6));
      expect(pose.lift, closeTo(1, 1e-6));
      expect(pose.moving, isTrue);
    });

    test('half-way it is lifted and scaled, on its way', () {
      final pose = _pose(leg, 95);
      expect(pose.rect.left, inExclusiveRange(10, 200));
      expect(pose.rect.top, lessThan(100 - 2.8));
      expect(pose.scale, inExclusiveRange(1.03, 1.07));
      expect(pose.lift, 1);
    });

    test('at 80 %: at the target, up 2.8 pt, scale 1.03', () {
      final pose = _pose(leg, 152);
      expect(pose.rect.left, closeTo(200, 1e-6));
      expect(pose.rect.top, closeTo(100 - 2.8, 1e-6));
      expect(pose.scale, closeTo(1.03, 1e-6));
    });

    test('after 190 ms it rests at the target', () {
      expect(_pose(leg, 190), restingPose(leg.to));
    });

    test('a move under 10 pt is a plain 140 ms slide without a lift', () {
      final short = Leg(Duration.zero, _at(0), _at(6), LegStyle.move);
      final half = legPose(short, _ms * 70, 1);
      expect(half.rect.left, inExclusiveRange(0, 6));
      expect((half.rect.top, half.scale, half.lift), (100, 1, 0));
      expect(
        legPose(short, _ms * 140, 1).rect,
        rectMoreOrLessEquals(short.to.rect),
      );
    });

    test('the deal lifts 12 pt', () {
      final pose = _pose(_leg(LegStyle.deal), 60);
      expect(pose.rect.top, closeTo(100 - 12, 1e-6));
    });
  });

  test(
    'a leg that begins while the last still moves carries on from there',
    () {
      final first = Leg(Duration.zero, _at(0), _at(200), LegStyle.move);
      final next = Leg(_ms * 60, _at(200), _at(400), LegStyle.move);
      final joined = next.after(first, 1);
      final there = legPose(first, _ms * 60, 1).rect;
      expect(legPose(joined, _ms * 61, 1).rect.left, closeTo(there.left, 1));
      expect(
        legPose(next, _ms * 61, 1).rect.left,
        closeTo(200, 1),
        reason: 'unjoined',
      );
      expect(legPose(joined, _ms * 250, 1), restingPose(next.to));
      final later = Leg(_ms * 190, _at(200), _at(400), LegStyle.move);
      expect(later.after(first, 1), same(later), reason: 'the last has landed');
    },
  );

  group('a flip (look.md §10.2)', () {
    final leg = _leg(LegStyle.move, flips: true);

    test('squeezes to its edge in 70 ms, showing the old side', () {
      final pose = _pose(leg, 35);
      expect(pose.flip, inExclusiveRange(0, 1));
      expect(pose.faceUp, isFalse);
      expect(_pose(leg, 70).flip, closeTo(0, 1e-6));
    });

    test('springs open with the new side, overshooting a little', () {
      final opening = [for (var ms = 71; ms < 180; ms++) _pose(leg, ms)];
      expect(opening.every((p) => p.faceUp), isTrue);
      expect(opening.map((p) => p.flip).reduce(math.max), greaterThan(1));
      expect(_pose(leg, 180).flip, 1);
    });

    test('in the deal it starts 290 ms into the move', () {
      final deal = _leg(LegStyle.deal, flips: true);
      expect((_pose(deal, 289).flip, _pose(deal, 289).faceUp), (1, false));
      expect(_pose(deal, 290 + 35).flip, lessThan(1));
      expect(_pose(deal, 290 + 180), restingPose(deal.to));
    });
  });

  test('a run ripples, 14 ms a card; the sweep 3 ms a card in any pile', () {
    final from = board(piles: {6: 'Kd', 7: '9s Qs Jh Tc'}, down: {7: 1});
    final to = board(piles: {6: 'Kd Qs Jh Tc', 7: '9s'}, down: {7: 0});
    expect(
      [for (var i = 0; i < 4; i++) legDelay(LegStyle.move, from, to, 6, i)],
      [Duration.zero, Duration.zero, _ms * 14, _ms * 28],
    );
    expect(stepLength(LegStyle.move, from, to), _ms * (28 + 190));

    final stock = board(piles: {0: 'Kd Qs Jh Tc 9s'});
    expect(legDelay(LegStyle.move, from, stock, stockPile, 4), Duration.zero);
    expect(legDelay(LegStyle.sweep, from, stock, stockPile, 4), _ms * 12);
  });

  group('the deal (look.md §10.4)', () {
    final dealt6 = dealt(6);
    final states = dealStates(dealt6)!;

    test('starts with all 52 cards face down on the stock place', () {
      expect(states.first.piles[stockPile], hasLength(52));
      expect(states.first.piles.skip(1).every((p) => p.isEmpty), isTrue);
      expect(states.first.piles[stockPile].last, dealt6.piles[6].first);
      expect(states.last, same(dealt6));
      expect(states, hasLength(29));
    });

    test('deals row by row, the last card of each column face up', () {
      final row1 = states[7];
      for (var c = 0; c < columnCount; c++) {
        expect(row1.piles[firstColumnPile + c], [
          dealt6.piles[firstColumnPile + c].first,
        ]);
      }
      expect(row1.down, [0, 1, 1, 1, 1, 1, 1]);
      expect(states[8].piles[7], dealt6.piles[7]);
      expect(states[8].down[1], 1);
    });

    test('is no deal for a game already under way', () {
      expect(dealStates(nearWon), isNull);
    });
  });

  group('a drop after a drag', () {
    final place = _at(0);
    final held = heldPose(place, const Offset(120, 30), 1);

    test(
      'the held card is up 8 pt, scale 1.07, lifted, where the finger has it',
      () {
        expect(held.rect, place.rect.shift(const Offset(120, 30 - 8)));
        expect(held.scale, closeTo(1.07, 1e-6));
        expect(held.lift, 1);
        expect(held.moving, isTrue);
      },
    );

    test('sets off held, as it was let go, then settles in 152 ms', () {
      final leg = Leg(
        _ms * 10,
        place.at(place.rect.shift(const Offset(120, 30))),
        _at(200),
        LegStyle.drop,
      );
      for (final ms in [-5, 0]) {
        final pose = _pose(leg, ms);
        expect(pose.rect, rectMoreOrLessEquals(held.rect), reason: '$ms ms');
        expect(pose.scale, closeTo(1.07, 1e-6));
        expect(pose.lift, 1);
      }
      expect(_pose(leg, 60).rect.left, inExclusiveRange(120, 200));
      expect(_pose(leg, 114).rect.left, closeTo(200, 1e-6));
      expect(_pose(leg, 180), restingPose(leg.to));
    });

    test('even a short way keeps the lift and settles', () {
      final leg = Leg(
        Duration.zero,
        place.at(place.rect.shift(const Offset(3, 0))),
        place,
        LegStyle.drop,
      );
      expect(legPose(leg, _ms * 60, 1).lift, 1);
      expect(legPose(leg, _ms * 180, 1), restingPose(place));
    });
  });
}
