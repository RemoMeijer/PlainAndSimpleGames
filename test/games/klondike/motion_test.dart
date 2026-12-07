import 'package:flutter/scheduler.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:plainsimplegames/games/klondike/board.dart';
import 'package:plainsimplegames/games/klondike/cascade.dart';
import 'package:plainsimplegames/games/klondike/motion.dart';
import 'package:plainsimplegames/session/win_card.dart';
import 'package:plainsimplegames/retro/card_back.dart';
import 'package:plainsimplegames/retro/card_face.dart';
import 'package:plainsimplegames_core/engine/rules.dart';
import 'package:plainsimplegames_core/games/klondike/state.dart';

import 'harness.dart';

// Deal 6 (draw 1): 3♦ (pile 9, on a face-down card) fits on 4♠ (pile 6); 7♥ (pile 7) fits
// nowhere; the stock gives T♠ first.

const _ms = Duration(milliseconds: 1);

/// Animations running: one per ticking controller (look.md §15.4: none while idle).
int get _ticking => SchedulerBinding.instance.transientCallbackCount;

Finder _in(int card, Type type) => find.descendant(
  of: find.byKey(ValueKey(card)),
  matching: find.byType(type),
);

/// [card]'s horizontal and vertical scale.
(double, double) _scaleOf(WidgetTester tester, int card) {
  final m = tester.widget<Transform>(_in(card, Transform)).transform;
  return (m.entry(0, 0), m.entry(1, 1));
}

CustomPainter? _painterOf(WidgetTester tester, int card) =>
    tester.widget<CustomPaint>(_in(card, CustomPaint)).painter;

/// One sheet point on the board as shown.
double _point(WidgetTester tester, int card) =>
    shownRect(tester, card).width / 48;

void main() {
  testWidgets(
    'a move lifts the card, slides and settles; what it exposes flips',
    (tester) async {
      final c = await pumpScreen(tester);
      final column = c.state.piles[9];
      final exposed = column[column.length - 2];
      await tapCard(tester, card('3d'));
      await tester.pump();

      await tester.pump(_ms * 35);
      expect(_painterOf(tester, exposed), isA<CardBackPainter>());
      expect(_scaleOf(tester, exposed).$1, inExclusiveRange(0, 1));

      await tester.pump(_ms * 60);
      final (sx, sy) = _scaleOf(tester, card('3d'));
      expect(sy, inExclusiveRange(1.03, 1.07), reason: 'half-way: lifted');
      expect(sx, sy);
      expect((_painterOf(tester, card('3d'))! as CardFacePainter).lift, 1);
      expect(_painterOf(tester, exposed), isA<CardFacePainter>());

      // A controller stops in the first frame after its end.
      await tester.pump(_ms * 96);
      expect(_scaleOf(tester, card('3d')), (1, 1));
      expect((_painterOf(tester, card('3d'))! as CardFacePainter).lift, 0);
      expectAllInPlace(tester, c.state);
      expect(_ticking, 0);
      final motion = tester
          .widget<KlondikeBoard>(find.byType(KlondikeBoard))
          .motion;
      expect(motion.states, [
        same(c.state),
      ], reason: 'only the last state is left');
    },
  );

  testWidgets('a draw moves the card to the waste and flips it on the way', (
    tester,
  ) async {
    final c = await pumpScreen(tester);
    await tapSlot(tester, c.state, stockPile);
    await tester.pump();
    await tester.pump(_ms * 35);
    expect(_painterOf(tester, card('Ts')), isA<CardBackPainter>());
    expect(_scaleOf(tester, card('Ts')).$1, lessThan(1));
    await tester.pump(_ms * 60);
    expect(_painterOf(tester, card('Ts')), isA<CardFacePainter>());
    await tester.pump(_ms * 96);
    expectAllInPlace(tester, c.state);
    expect(_ticking, 0);
  });

  testWidgets('the finish sends the cards home one by one, 60 ms apart', (
    tester,
  ) async {
    await pumpScreen(tester, rules: TestRules(startState: nearWon));
    final finish = [
      for (final name in 'Kc Kd Kh Ks Qc Qh Qs'.split(' ')) card(name),
    ];
    final rest = {for (final card in finish) card: shownRect(tester, card)};
    await tapCard(tester, card('Qd'));
    await tester.pump();
    final setOff = <int, int>{};
    // Until the last has landed: then the cascade takes the cards off the table.
    for (var ms = 5; ms <= 740; ms += 5) {
      await tester.pump(_ms * 5);
      for (final card in finish) {
        if (shownRect(tester, card) != rest[card]) {
          setOff.putIfAbsent(card, () => ms);
        }
      }
    }
    final times = setOff.values.toList()..sort();
    expect(times, hasLength(7));
    expect(times.first, 195, reason: 'once Q♦ has landed, 190 ms in');
    for (var i = 1; i < times.length; i++) {
      expect(times[i] - times[i - 1], 60);
    }
    await tester.pumpAndSettle();
    expect(_ticking, 0);
  });

  testWidgets(
    'a fresh game is dealt from the stock place when its screen opens',
    (tester) async {
      final c = await pumpScreen(tester, settle: false);
      final stock = boardLayout(tester, c.state).slots[stockPile];
      final first = c.state.piles[firstColumnPile].single;
      await tester.pump();
      expect(shownRect(tester, first).left, moreOrLessEquals(stock.left));
      expect(_painterOf(tester, first), isA<CardBackPainter>());

      // No sweep: the last card sets off 80 + 27 × 26 ms in and has flipped 470 ms later.
      await tester.pump(dealLead + dealGap * 27 + _ms * 469);
      expect(_ticking, greaterThan(0));
      await tester.pump(_ms * 2);
      expect(_ticking, 0);
      expectAllInPlace(tester, c.state);
    },
  );

  testWidgets('a resumed game that has started shows its board at once', (
    tester,
  ) async {
    final c = await pumpScreen(tester, settle: false, played: [move(9, 6)]);
    expect(c.started, isTrue);
    await tester.pump();
    expect(_ticking, 0);
    expectAllInPlace(tester, c.state);
  });

  testWidgets('during the deal Undo and Deal again wait; Home finishes it', (
    tester,
  ) async {
    final c = await pumpScreen(tester, settle: false);
    final dealt6 = c.state;
    await tester.pump();
    await tester.pump(_ms * 300);
    await tester.tap(chip('Deal again'));
    await tester.tap(chip('Undo'));
    await tester.pump();
    expect(c.seed, 6);
    expect(c.state, same(dealt6));
    expect(_ticking, greaterThan(0), reason: 'the deal goes on');

    await tester.tap(chip('Home'));
    await tester.pump(_ms * 200);
    expect(_ticking, 0);
    expectAllInPlace(tester, dealt6);
  });

  testWidgets(
    'Deal again sweeps the cards onto the stock and deals them row by row; taps wait',
    (tester) async {
      final c = await pumpScreen(tester);
      await tester.tap(chip('Deal again'));
      await tester.pump();
      final dealt7 = c.state;
      expect(c.seed, 7);
      final stock = boardLayout(tester, dealt7).slots[stockPile];
      final first = dealt7.piles[firstColumnPile].single;
      final last = dealt7.piles[pileCount - 1].last;

      await tester.pump(dealAfterSweep);
      // Every card waits on the stock, face down; only each level's top card is built.
      expect([first, last].any(isBuilt), isTrue);
      for (var card = 0; card < 52; card++) {
        if (!isBuilt(card)) continue;
        expect(shownRect(tester, card).left, moreOrLessEquals(stock.left));
        expect(_painterOf(tester, card), isA<CardBackPainter>());
      }

      await tester.pump(dealLead + dealGap * 4);
      await tapSlot(tester, c.state, stockPile);
      expect(c.state, same(dealt7), reason: 'taps wait for the deal');
      expect(c.started, isFalse);

      // The last card sets off 26 ms after the 27 before it, moves 300 ms and flips as it
      // lands, 290 ms in: the deal ends 1682 ms after Deal again.
      final end = dealAfterSweep + dealLead + dealGap * 27 + _ms * 470;
      await tester.pump(end - dealAfterSweep - dealLead - dealGap * 4 - _ms);
      expect(_ticking, greaterThan(0));
      expect(_painterOf(tester, last), isA<CardFacePainter>());
      await tester.pump(_ms * 2);
      expect(_ticking, 0);
      expectAllInPlace(tester, dealt7);
    },
  );

  testWidgets('an illegal tap shakes the card 3 pt each way, then it rests', (
    tester,
  ) async {
    await pumpScreen(tester);
    final rest = shownRect(tester, card('7h'));
    final point = _point(tester, card('7h'));
    await tapCard(tester, card('7h'));
    await tester.pump();
    final offsets = <double>[];
    for (var ms = 0; ms <= shakeDuration.inMilliseconds; ms++) {
      await tester.pump(_ms);
      offsets.add((shownRect(tester, card('7h')).left - rest.left) / point);
    }
    expect(offsets.reduce((a, b) => a < b ? a : b), closeTo(-3, 0.1));
    expect(offsets.reduce((a, b) => a > b ? a : b), closeTo(3, 0.1));
    expect(shownRect(tester, card('7h')), rectMoreOrLessEquals(rest));
    expect(_ticking, 0);
  });

  testWidgets(
    'the win card rises 1.6 s into the cascade, in 320 ms, while the table chips fade in 180 ms',
    (tester) async {
      final c = await pumpScreen(tester, rules: TestRules(startState: nearWon));
      await tapCard(tester, card('Qd'));
      await pumpFinish(tester);
      expect(c.outcome, Outcome.won);
      // The cascade's first frame, then just before 1.6 s.
      await tester.pump();
      await tester.pump(winRiseAfter - _ms);
      expect(find.byType(WinCard), findsNothing);
      await tester.pump(_ms);
      Opacity winCard() => tester.widget<Opacity>(
        find.ancestor(of: find.byType(WinCard), matching: find.byType(Opacity)),
      );
      Opacity undoChip() => tester.widget<Opacity>(
        find.ancestor(of: chip('Undo'), matching: find.byType(Opacity)).first,
      );

      await tester.pump();
      expect(winCard().opacity, 0);
      expect(undoChip().opacity, 1);
      final low = tester.getRect(find.byType(WinCard));

      await tester.pump(_ms * 90);
      expect(undoChip().opacity, closeTo(.5, 1e-6));
      expect(winCard().opacity, inExclusiveRange(0, 1));

      await tester.pump(_ms * 90);
      expect(chip('Undo'), findsNothing);
      await tester.pump(_ms * 141);
      expect(winCard().opacity, 1);
      final up = tester.getRect(find.byType(WinCard));
      expect(low.top - up.top, closeTo(60 + up.height * .02, 1));
    },
  );

  group('with reduced motion everything ends in the same frame', () {
    testWidgets('the deal', (tester) async {
      final c = await pumpScreen(tester, reduceMotion: true);
      await tester.tap(chip('Deal again'));
      await tester.pump();
      expect(c.seed, 7);
      expectAllInPlace(tester, c.state);
      expect(_ticking, 0);
    });

    testWidgets('the win card', (tester) async {
      await pumpScreen(
        tester,
        rules: TestRules(startState: nearWon),
        reduceMotion: true,
      );
      await tapCard(tester, card('Qd'));
      await tester.pump();
      expect(
        tester
            .widget<Opacity>(
              find.ancestor(
                of: find.byType(WinCard),
                matching: find.byType(Opacity),
              ),
            )
            .opacity,
        1,
      );
      expect(chip('Undo'), findsNothing);
      expect(_ticking, 0);
    });
  });
}
