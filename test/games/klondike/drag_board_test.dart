import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:plainsimplegames/games/klondike/board.dart';
import 'package:plainsimplegames/games/klondike/card_motion.dart';
import 'package:plainsimplegames/games/klondike/drag.dart';
import 'package:plainsimplegames/games/klondike/layout.dart';
import 'package:plainsimplegames/games/klondike/motion.dart';
import 'package:plainsimplegames/l10n/app_localizations.dart';
import 'package:plainsimplegames/shell/large_screen_scale.dart';

import 'harness.dart';

// The drag on a bare board (no screen around it, so no insets kept free) and the pure
// helpers of drag.dart. Deal 6 (draw 1): 4♠ alone tops pile 6.

const _ms = Duration(milliseconds: 1);

/// A bare board on the whole view, [screen] big, showing [motion], with [gestureInsets] at its
/// sides.
Future<void> _pumpBoard(
  WidgetTester tester,
  BoardMotion motion, {
  ValueChanged<int>? onCardTap,
  ValueChanged<CardDrop>? onCardDrop,
  double gestureInsets = 0,
  Size screen = const Size(360, 780),
}) async {
  tester.view
    ..physicalSize = screen * 3
    ..devicePixelRatio = 3
    ..systemGestureInsets = FakeViewPadding(
      left: gestureInsets * 3,
      right: gestureInsets * 3,
    );
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      builder: (context, child) => LargeScreenScale(child: child!),
      home: KlondikeBoard(
        motion: motion,
        onCardTap: onCardTap ?? (_) {},
        onStockTap: () {},
        onCardDrop: onCardDrop ?? (_) {},
        deck: DeckSide.right,
      ),
    ),
  );
}

void main() {
  testWidgets('a drag starting in a system gesture zone is left to it', (
    tester,
  ) async {
    final motion = BoardMotion(vsync: tester, shown: dealt(6));
    addTearDown(motion.dispose);
    final drops = <CardDrop>[];
    await _pumpBoard(tester, motion, onCardDrop: drops.add, gestureInsets: 30);
    // 4♠ tops the first column, which reaches into the zone: a bare board ignores the insets.
    final rect = shownRect(tester, card('4s'));
    expect(rect.left, lessThan(30));
    expect(rect.right, greaterThan(30));
    for (final x in [rect.left + 5, 29.0, rect.right - 5]) {
      final gesture = await tester.startGesture(Offset(x, rect.center.dy));
      await gesture.moveBy(const Offset(0, 100));
      await tester.pump();
      await gesture.up();
      await tester.pump();
    }
    expect(drops, hasLength(1), reason: 'only the drag from outside the zone');
    expect(drops.single.pile, 6);
  });

  testWidgets(
    'on a tablet, where the app is drawn bigger, every column lifts',
    (tester) async {
      final shown = dealt(6);
      final motion = BoardMotion(vsync: tester, shown: shown);
      addTearDown(motion.dispose);
      final drops = <CardDrop>[];
      await _pumpBoard(
        tester,
        motion,
        onCardDrop: drops.add,
        gestureInsets: 24,
        screen: const Size(800, 1280),
      );
      for (var pile = 6; pile <= 12; pile++) {
        final top = shownRect(tester, shown.piles[pile].last).center;
        await tester.dragFrom(top, const Offset(0, 100));
        await tester.pumpAndSettle();
      }
      expect([for (final d in drops) d.pile], [6, 7, 8, 9, 10, 11, 12]);
    },
  );

  for (final screen in const [Size(400, 800), Size(800, 1280)]) {
    testWidgets('a held card stays under the finger on $screen', (
      tester,
    ) async {
      final shown = dealt(6);
      final motion = BoardMotion(vsync: tester, shown: shown);
      addTearDown(motion.dispose);
      await _pumpBoard(tester, motion, screen: screen);
      final held = shown.piles[6].last;
      final rest = shownRect(tester, held);
      // A held card is raised this much above where the finger carries it (look.md §10).
      final raised = Offset(0, -LegStyle.drop.lift * rest.width / 48);
      final gesture = await tester.startGesture(rest.center);
      // The first move passes the touch slop, the second follows the pickup.
      var finger = Offset.zero;
      for (final step in const [Offset(0, 40), Offset(100, 200)]) {
        finger += step;
        await gesture.moveBy(step);
        await tester.pump();
        expect(
          shownRect(tester, held).center - rest.center,
          offsetMoreOrLessEquals(finger + raised, epsilon: 1e-6),
        );
      }
      await gesture.up();
      await tester.pump();
    });
  }

  testWidgets('on a tablet a drop lands on the pile under the finger', (
    tester,
  ) async {
    final motion = BoardMotion(vsync: tester, shown: dealt(6));
    addTearDown(motion.dispose);
    final drops = <CardDrop>[];
    await _pumpBoard(
      tester,
      motion,
      onCardDrop: drops.add,
      screen: const Size(800, 1280),
    );
    final from = shownRect(tester, card('3d')).center;
    final to = shownRect(tester, card('4s')).center;
    await tester.dragFrom(from, to - from);
    await tester.pump();
    expect(drops.single.to, 6);
  });

  group('during a group, the board where it ends decides', () {
    // The first step uncovers K♦ but leaves it face down; it turns up only in the second.
    final start = board(piles: {6: 'Kd Qc', 8: 'Ah'}, down: {6: 1});
    final step = board(piles: {4: 'Ah', 6: 'Kd Qc'}, down: {6: 1});
    final end = board(piles: {4: 'Ah', 7: 'Qc', 6: 'Kd'});

    Future<BoardMotion> pumpStep(
      WidgetTester tester, {
      ValueChanged<int>? onCardTap,
      ValueChanged<CardDrop>? onCardDrop,
    }) async {
      final motion = BoardMotion(vsync: tester, shown: start);
      addTearDown(motion.dispose);
      await _pumpBoard(
        tester,
        motion,
        onCardTap: onCardTap,
        onCardDrop: onCardDrop,
      );
      motion.play(start, [step, end], animate: true);
      await tester.pump();
      await tester.pump(_ms * 100);
      expect(motion.to, same(step), reason: 'still in the first step');
      return motion;
    }

    testWidgets('a tap on a card face down now but free at the end', (
      tester,
    ) async {
      final tapped = <int>[];
      await pumpStep(tester, onCardTap: tapped.add);
      await tapCard(tester, card('Kd'));
      expect(tapped, [card('Kd')]);
      await tester.pumpAndSettle();
    });

    testWidgets('a drag of it shows the end first, then holds the card', (
      tester,
    ) async {
      final drops = <CardDrop>[];
      final motion = await pumpStep(tester, onCardDrop: drops.add);
      final rect = shownRect(tester, card('Kd'));
      final gesture = await tester.startGesture(
        rect.topCenter + Offset(0, rect.height * 0.05),
      );
      await gesture.moveBy(const Offset(0, 200));
      await tester.pump();
      expect(motion.isMoving, isFalse);
      expect(motion.to, same(end));
      await gesture.up();
      await tester.pump();
      expect(drops.single.pile, 6);
      expect(drops.single.index, 0);
      expect(drops.single.rects.keys, [card('Kd')]);
    });
  });

  group('dropTarget', () {
    final state = dealt(6);
    final l = layout(state, const Size(360, 700), deck: DeckSide.right);

    Rect at(Rect place, double dx, double dy) => Rect.fromLTWH(
      place.left + dx,
      place.top + dy,
      l.cardSize.width,
      l.cardSize.height,
    );

    test('is the pile whose card or slot the card overlaps most', () {
      final six = l.cards[state.piles[6].last]!.rect;
      expect(dropTarget(l, state, at(six, 0, 20)), 6);
      // Mostly over the next column.
      expect(dropTarget(l, state, at(six, l.cardSize.width * 0.8, 0)), 7);
      expect(dropTarget(l, state, at(l.slots[3], 0, 5)), 3);
    });

    test('takes a column anywhere along its cards', () {
      final column = state.piles[12];
      final low = l.cards[column.first]!.rect;
      expect(dropTarget(l, state, at(low, 0, 0)), 12);
    });

    test('is null over no pile', () {
      expect(dropTarget(l, state, at(l.slots[6], 0, 500)), isNull);
    });
  });
}
