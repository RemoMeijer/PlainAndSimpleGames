import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:plainsimplegames/games/klondike/board.dart';
import 'package:plainsimplegames/games/klondike/motion.dart';
import 'package:plainsimplegames_core/engine/rules.dart';
import 'package:plainsimplegames_core/games/klondike/move.dart';
import 'package:plainsimplegames_core/games/klondike/options.dart';
import 'package:plainsimplegames_core/games/klondike/state.dart';

import 'harness.dart';

// The deals used here, by seed (draw 1 unless stated):
// - 1: tapping Q♥ (pile 10) moves it onto K♠ (pile 9); A♠ (pile 6), A♥ (pile 11) and 2♥
//   (pile 8) could then go up, but stay where they are.
// - 6: 3♦ (pile 9) fits on 4♠ (pile 6); 7♥ (pile 7) fits nowhere; the stock gives T♠, J♣, 5♠
//   first.

void main() {
  group('a tap on a card', () {
    testWidgets(
      'plays only its own move, each card landing where layout() puts it',
      (tester) async {
        final c = await pumpScreen(tester, seeds: [1]);
        final start = c.state;
        await tapCard(tester, card('Qh'));
        await tester.pumpAndSettle();

        expect(rules.hash(c.state), rules.hash(played(start, [move(10, 9)])));
        expect(c.state.piles[6].last, card('As'), reason: 'no auto-move (C5)');
        expect(c.state.moves, 1);
        expectAllInPlace(tester, c.state);
        expect(find.text('Moves: 1'), findsOneWidget);

        await tester.tap(find.byTooltip('Undo'));
        await tester.pumpAndSettle();
        expect(c.state, same(start));
        expectAllInPlace(tester, start);
      },
    );

    testWidgets('animates the steps of a group one after another', (
      tester,
    ) async {
      // Q♦ goes up, then the finish sends Q♣ (pile 7) up first.
      final c = await pumpScreen(tester, rules: TestRules(startState: nearWon));
      final start = c.state;
      final queenFrom = shownRect(tester, card('Qd'));
      final nextFrom = shownRect(tester, card('Qc'));
      await tapCard(tester, card('Qd'));
      await tester.pump();
      await tester.pump(stepDuration ~/ 2);

      final queenTo = layoutRect(tester, c.state, card('Qd'));
      final nextTo = layoutRect(tester, c.state, card('Qc'));
      final queen = shownRect(tester, card('Qd'));
      expect(queen, isNot(rectMoreOrLessEquals(queenFrom)));
      expect(queen, isNot(rectMoreOrLessEquals(queenTo)));
      expect(
        shownRect(tester, card('Qc')),
        rectMoreOrLessEquals(nextFrom),
        reason: 'waits its turn',
      );

      await tester.pump(stepDuration);
      await tester.pump(stepDuration ~/ 2);
      final next = shownRect(tester, card('Qc'));
      expect(next, isNot(rectMoreOrLessEquals(nextFrom)));
      expect(next, isNot(rectMoreOrLessEquals(nextTo)));
      expect(shownRect(tester, card('Qd')), rectMoreOrLessEquals(queenTo));

      await tester.pumpAndSettle();
      expectAllInPlace(tester, c.state);
      expect(c.state, isNot(same(start)));
    });

    testWidgets('with no legal move shakes the card and changes nothing', (
      tester,
    ) async {
      final c = await pumpScreen(tester);
      final before = c.state;
      var notified = 0;
      c.addListener(() => notified++);
      final rest = shownRect(tester, card('7h'));

      await tapCard(tester, card('7h'));
      await tester.pump();
      await tester.pump(shakeDuration ~/ 4);
      final shaken = shownRect(tester, card('7h'));
      expect(shaken.left, isNot(moreOrLessEquals(rest.left)));
      expect(shaken.top, rest.top);

      await tester.pumpAndSettle();
      expect(shownRect(tester, card('7h')), rectMoreOrLessEquals(rest));
      expect(c.state, same(before));
      expect(notified, 0);
      expect(c.started, isFalse);
    });

    testWidgets('during a step first shows where it ends, then acts on that', (
      tester,
    ) async {
      final c = await pumpScreen(tester, seeds: [1]);
      final start = c.state;
      await tapCard(tester, card('Qh'));
      await tester.pump();
      await tester.pump(stepDuration ~/ 2);
      final stepEnd = c.state;
      expect(
        shownRect(tester, card('Qh')),
        isNot(rectMoreOrLessEquals(layoutRect(tester, start, card('Qh')))),
        reason: 'the step is still under way',
      );
      expect(
        shownRect(tester, card('Qh')),
        isNot(rectMoreOrLessEquals(layoutRect(tester, stepEnd, card('Qh')))),
        reason: 'the step is still under way',
      );

      await tapSlot(tester, stepEnd, stockPile);
      await tester.pump();
      expect(
        rules.hash(c.state),
        rules.hash(played(stepEnd, [const KlondikeMove.draw()])),
      );
      // The queen is already where it ends; only the drawn card moves.
      expect(
        shownRect(tester, card('Qh')),
        rectMoreOrLessEquals(layoutRect(tester, c.state, card('Qh'))),
      );
      await tester.pumpAndSettle();
      expectAllInPlace(tester, c.state);

      await tester.tap(find.byTooltip('Undo'));
      await tester.pumpAndSettle();
      expect(c.state, same(stepEnd), reason: 'the draw was a group of its own');
    });
    testWidgets(
      'during a step first shows where it ends, even when it then only shakes',
      (tester) async {
        final c = await pumpScreen(tester, seeds: [1]);
        await tapCard(tester, card('Qh'));
        await tester.pump();
        await tester.pump(stepDuration ~/ 2);
        final stepEnd = c.state;

        // 6♠ fits nowhere, during the step or after it.
        final rest = shownRect(tester, card('6s'));
        await tapCard(tester, card('6s'));
        await tester.pump();
        await tester.pump(shakeDuration ~/ 4);
        expect(c.state, same(stepEnd));
        expect(
          shownRect(tester, card('Qh')),
          rectMoreOrLessEquals(layoutRect(tester, stepEnd, card('Qh'))),
        );
        expect(
          shownRect(tester, card('6s')).left,
          isNot(moreOrLessEquals(rest.left)),
        );
        await tester.pumpAndSettle();
        expectAllInPlace(tester, stepEnd);
      },
    );
  });

  group('the stock', () {
    testWidgets('draws, and once empty turns the waste back over', (
      tester,
    ) async {
      final c = await pumpScreen(tester);
      await tapSlot(tester, c.state, stockPile);
      await tester.pumpAndSettle();
      expect(c.state.piles[wastePile], [card('Ts')]);
      expect(c.state.moves, 1);
      expectAllInPlace(tester, c.state);

      while (c.state.piles[stockPile].isNotEmpty) {
        await tapSlot(tester, c.state, stockPile);
        await tester.pumpAndSettle();
      }
      final waste = c.state.piles[wastePile];
      expect(waste, isNotEmpty);
      await tapSlot(tester, c.state, stockPile);
      await tester.pumpAndSettle();
      expect(c.state.piles[stockPile], waste.reversed.toList());
      expect(c.state.piles[wastePile], isEmpty);
      expect(c.state.recycles, 1);
      expectAllInPlace(tester, c.state);
    });
  });

  group('tap handlers', () {
    testWidgets('only face-up column cards and the stock top have one', (
      tester,
    ) async {
      final c = await pumpScreen(tester);
      final s = c.state;
      for (var pile = firstColumnPile; pile < pileCount; pile++) {
        final cards = s.piles[pile];
        for (var i = 0; i < cards.length; i++) {
          expect(
            hasTapHandler(tester, cards[i]),
            i == cards.length - 1,
            reason: 'pile $pile, card $i',
          );
        }
      }
      final stock = s.piles[stockPile];
      expect(hasTapHandler(tester, stock.last), isTrue);
      for (final hidden in stock.take(stock.length - 1)) {
        expect(hasTapHandler(tester, hidden), isFalse);
      }
    });

    testWidgets('draw 3: the fanned cards under the waste top have none', (
      tester,
    ) async {
      final c = await pumpScreen(
        tester,
        rules: TestRules(draw: DrawCount.three),
      );
      await tapSlot(tester, c.state, stockPile);
      await tester.pumpAndSettle();
      final drawn = c.state;
      expect(drawn.piles[wastePile], [card('Ts'), card('Jc'), card('5s')]);
      expect(hasTapHandler(tester, card('5s')), isTrue);
      expect(hasTapHandler(tester, card('Jc')), isFalse);
      expect(hasTapHandler(tester, card('Ts')), isFalse);

      // Tapping what shows of a covered card does nothing, not even a shake.
      final ten = shownRect(tester, card('Ts'));
      await tester.tapAt(ten.centerLeft + Offset(ten.width * 0.1, 0));
      await tester.pump();
      await tester.pump(shakeDuration ~/ 4);
      expect(shownRect(tester, card('Ts')), ten);
      expect(c.state, same(drawn));
    });
  });

  testWidgets(
    'with reduced motion, cards jump to their places and do not shake',
    (tester) async {
      final c = await pumpScreen(tester, seeds: [1], reduceMotion: true);
      await tapCard(tester, card('Qh'));
      await tester.pump();
      expect(c.state.moves, 1);
      expectAllInPlace(tester, c.state);
      await tester.pump(stepDuration ~/ 2);
      expectAllInPlace(tester, c.state);

      // 6♠ fits nowhere.
      final rest = shownRect(tester, card('6s'));
      await tapCard(tester, card('6s'));
      await tester.pump();
      await tester.pump(shakeDuration ~/ 4);
      expect(shownRect(tester, card('6s')), rest);
    },
  );

  testWidgets('with reduced motion, the finish jumps straight to the win', (
    tester,
  ) async {
    final c = await pumpScreen(
      tester,
      rules: TestRules(startState: nearWon),
      reduceMotion: true,
    );
    await tapCard(tester, card('Qd'));
    await tester.pump();
    expect(c.outcome, Outcome.won);
    expectAllInPlace(tester, c.state);
  });

  testWidgets(
    'a win shows a message once the cards are up; its Deal again deals at once',
    (tester) async {
      final c = await pumpScreen(
        tester,
        seeds: [1, 2],
        rules: TestRules(startState: nearWon),
      );
      await tapCard(tester, card('Qd'));
      await tester.pump();
      await tester.pump(stepDuration);
      expect(c.outcome, Outcome.won);
      expect(
        find.text('You won!'),
        findsNothing,
        reason: 'the finish still plays',
      );

      await tester.pumpAndSettle();
      expect(find.text('You won!'), findsOneWidget);
      // Q♦ and the seven cards the finish sent up (C11).
      expect(c.state.moves, 8);
      expectAllInPlace(tester, c.state);
      for (var card = 0; card < 52; card++) {
        expect(hasTapHandler(tester, card), isFalse, reason: 'card $card');
      }
      expect(isEnabled(tester, 'Undo'), isFalse);

      await tester.tap(find.widgetWithText(FilledButton, 'Deal again'));
      await tester.pumpAndSettle();
      expect(find.byType(AlertDialog), findsNothing);
      expect(c.seed, 2);
      expect(find.text('You won!'), findsNothing);
    },
  );

  testWidgets('cards and buttons have screen-reader labels', (tester) async {
    final semantics = tester.ensureSemantics();
    final c = await pumpScreen(tester);
    expect(
      semanticsOf(tester, card('7h')),
      isSemantics(label: 'seven of hearts', hasTapAction: true),
    );
    expect(
      semanticsOf(tester, card('5h')),
      isSemantics(label: 'face-down card', hasTapAction: false),
    );
    expect(
      semanticsOf(tester, c.state.piles[stockPile].last),
      isSemantics(label: 'stock', hasTapAction: true),
    );
    // The cards hidden under the stock's top card are left out.
    expect(find.bySemanticsLabel('stock'), findsOneWidget);
    // An IconButton's tooltip is its name for screen readers.
    for (final name in ['Home', 'Undo', 'Deal again']) {
      expect(
        tester.getSemantics(find.byTooltip(name)),
        isSemantics(tooltip: name, isButton: true),
        reason: name,
      );
    }
    semantics.dispose();
  });

  testWidgets('the board keeps out of the system gesture zones at the sides', (
    tester,
  ) async {
    // 30 logical pixels on each side at the harness's pixel ratio of 3.
    tester.view.systemGestureInsets = const FakeViewPadding(
      left: 90,
      right: 90,
    );
    final c = await pumpScreen(tester);
    final board = tester.getRect(find.byType(KlondikeBoard));
    final places = boardLayout(tester, c.state, left: 30, right: 30).cards;
    for (final MapEntry(key: card, value: rect) in places.entries) {
      final shown = shownRect(tester, card);
      expect(shown, rectMoreOrLessEquals(rect, epsilon: 1e-6));
      expect(shown.left, greaterThanOrEqualTo(board.left + 30));
      expect(shown.right, lessThanOrEqualTo(board.right - 30));
    }
  });
}
