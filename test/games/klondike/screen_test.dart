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
// - 1: tapping Q♥ (pile 10) moves it onto K♠ (pile 9), and the safe auto-moves then send A♠
//   (pile 6), A♥ (pile 11) and 2♥ (pile 8) up: a group of four steps.
// - 6: 3♦ (pile 9) fits on 4♠ (pile 6), with no auto-move after it; 7♥ (pile 7) fits nowhere;
//   the stock gives T♠, J♣, 5♠ first, none of which sets off an auto-move.

void main() {
  group('a tap on a card', () {
    testWidgets('plays its move and the auto-moves it sets off as one group, each card landing where '
        'layout() puts it', (tester) async {
      final c = await pumpScreen(tester, seeds: [1]);
      final start = c.state;
      await tapCard(tester, card('Qh'));
      await tester.pumpAndSettle();

      final group = [move(10, 9), move(6, 5), move(11, 4), move(8, 4)];
      expect(rules.hash(c.state), rules.hash(played(start, group)));
      expect(c.state.moves, 4);
      expectAllInPlace(tester, c.state);
      expect(find.text('Moves: 4'), findsOneWidget);

      // One group: a single undo takes all four moves back.
      await tester.tap(find.byTooltip('Undo'));
      await tester.pumpAndSettle();
      expect(c.state, same(start));
      expectAllInPlace(tester, start);
    });

    testWidgets('animates the steps of a group one after another', (
      tester,
    ) async {
      final c = await pumpScreen(tester, seeds: [1]);
      final start = c.state;
      final queenFrom = shownRect(tester, card('Qh'));
      final aceFrom = shownRect(tester, card('As'));
      await tapCard(tester, card('Qh'));
      await tester.pump();
      await tester.pump(stepDuration ~/ 2);

      final queenTo = layoutRect(tester, c.state, card('Qh'));
      final aceTo = layoutRect(tester, c.state, card('As'));
      final queen = shownRect(tester, card('Qh'));
      expect(queen, isNot(rectMoreOrLessEquals(queenFrom)));
      expect(queen, isNot(rectMoreOrLessEquals(queenTo)));
      expect(
        shownRect(tester, card('As')),
        rectMoreOrLessEquals(aceFrom),
        reason: 'waits its turn',
      );

      await tester.pump(stepDuration);
      await tester.pump(stepDuration ~/ 2);
      final ace = shownRect(tester, card('As'));
      expect(ace, isNot(rectMoreOrLessEquals(aceFrom)));
      expect(ace, isNot(rectMoreOrLessEquals(aceTo)));
      expect(shownRect(tester, card('Qh')), rectMoreOrLessEquals(queenTo));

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

    testWidgets(
      'during a cascade first shows where it ends, then acts on that',
      (tester) async {
        final c = await pumpScreen(tester, seeds: [1]);
        final start = c.state;
        await tapCard(tester, card('Qh'));
        await tester.pump();
        await tester.pump(stepDuration ~/ 2);
        final cascadeEnd = c.state;
        expect(
          shownRect(tester, card('As')),
          rectMoreOrLessEquals(layoutRect(tester, start, card('As'))),
          reason: 'the cascade is still in its first step',
        );

        await tapSlot(tester, cascadeEnd, stockPile);
        await tester.pump();
        expect(
          rules.hash(c.state),
          rules.hash(played(cascadeEnd, [const KlondikeMove.draw()])),
        );
        // Every card of the cascade is already where it ends; only the drawn card moves.
        for (final name in ['Qh', 'As', 'Ah', '2h']) {
          expect(
            shownRect(tester, card(name)),
            rectMoreOrLessEquals(layoutRect(tester, c.state, card(name))),
            reason: name,
          );
        }
        await tester.pumpAndSettle();
        expectAllInPlace(tester, c.state);

        await tester.tap(find.byTooltip('Undo'));
        await tester.pumpAndSettle();
        expect(
          c.state,
          same(cascadeEnd),
          reason: 'the draw was a group of its own',
        );
      },
    );
    testWidgets(
      'during a cascade first shows where it ends, even when it then only shakes',
      (tester) async {
        final c = await pumpScreen(tester, seeds: [1]);
        await tapCard(tester, card('Qh'));
        await tester.pump();
        await tester.pump(stepDuration ~/ 2);
        final cascadeEnd = c.state;

        // 6♠ fits nowhere, during the cascade or after it.
        final rest = shownRect(tester, card('6s'));
        await tapCard(tester, card('6s'));
        await tester.pump();
        await tester.pump(shakeDuration ~/ 4);
        expect(c.state, same(cascadeEnd));
        for (final name in ['Qh', 'As', 'Ah', '2h']) {
          expect(
            shownRect(tester, card(name)),
            rectMoreOrLessEquals(layoutRect(tester, cascadeEnd, card(name))),
            reason: name,
          );
        }
        expect(
          shownRect(tester, card('6s')).left,
          isNot(moreOrLessEquals(rest.left)),
        );
        await tester.pumpAndSettle();
        expectAllInPlace(tester, cascadeEnd);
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

  group('toolbar', () {
    (bool, bool, bool, bool) buttons(WidgetTester tester) => (
      isEnabled(tester, 'New game'),
      isEnabled(tester, 'Undo'),
      isEnabled(tester, 'Redo'),
      isEnabled(tester, 'Restart'),
    );

    testWidgets('Undo, Redo and Restart follow the game', (tester) async {
      final c = await pumpScreen(tester);
      final start = c.state;
      expect(buttons(tester), (true, false, false, false));

      await tapCard(tester, card('3d'));
      await tester.pumpAndSettle();
      final moved = c.state;
      expect(moved.piles[6], [card('4s'), card('3d')]);
      expect(buttons(tester), (true, true, false, true));

      // Undo moves the cards back in one animated step, not with a jump.
      final there = shownRect(tester, card('3d'));
      await tester.tap(find.byTooltip('Undo'));
      await tester.pump();
      await tester.pump(stepDuration ~/ 2);
      final back = layoutRect(tester, start, card('3d'));
      expect(shownRect(tester, card('3d')), isNot(rectMoreOrLessEquals(there)));
      expect(shownRect(tester, card('3d')), isNot(rectMoreOrLessEquals(back)));
      await tester.pumpAndSettle();
      expect(c.state, same(start));
      expect(buttons(tester), (true, false, true, false));
      expectAllInPlace(tester, start);

      await tester.tap(find.byTooltip('Redo'));
      await tester.pumpAndSettle();
      expect(c.state, same(moved));
      expect(buttons(tester), (true, true, false, true));
      expectAllInPlace(tester, moved);

      await tester.tap(find.byTooltip('Restart'));
      await tester.pumpAndSettle();
      expect(rules.hash(c.state), rules.hash(start));
      expect(c.state.moves, 0);
      expect(c.started, isTrue);
      expect(buttons(tester), (true, false, false, false));
      expectAllInPlace(tester, c.state);
    });

    testWidgets('New deals at once while the game has not started', (
      tester,
    ) async {
      final c = await pumpScreen(tester);
      await tester.tap(find.byTooltip('New game'));
      await tester.pumpAndSettle();
      expect(find.byType(AlertDialog), findsNothing);
      expect(c.seed, 7);
      expect(rules.hash(c.state), rules.hash(dealt(7)));
      expectAllInPlace(tester, c.state);
    });

    testWidgets(
      'New asks first once the game has started, even after Restart',
      (tester) async {
        final c = await pumpScreen(tester);
        await tapCard(tester, card('3d'));
        await tester.pumpAndSettle();
        await tester.tap(find.byTooltip('Restart'));
        await tester.pumpAndSettle();

        await tester.tap(find.byTooltip('New game'));
        await tester.pumpAndSettle();
        expect(find.text('Start a new game?'), findsOneWidget);
        await tester.tap(find.text('Cancel'));
        await tester.pumpAndSettle();
        expect(find.byType(AlertDialog), findsNothing);
        expect((c.seed, c.started), (6, true));

        await tester.tap(find.byTooltip('New game'));
        await tester.pumpAndSettle();
        await tester.tap(
          find.descendant(
            of: find.byType(AlertDialog),
            matching: find.text('New game'),
          ),
        );
        await tester.pumpAndSettle();
        expect((c.seed, c.started), (7, false));
        expectAllInPlace(tester, c.state);
      },
    );
  });

  testWidgets(
    'with reduced motion, cards jump to their places and do not shake',
    (tester) async {
      final c = await pumpScreen(tester, seeds: [1], reduceMotion: true);
      await tapCard(tester, card('Qh'));
      await tester.pump();
      expect(c.state.moves, 4);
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

  testWidgets(
    'a win shows a message once the cards are up; its New game deals at once',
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
        reason: 'the cascade still plays',
      );

      await tester.pumpAndSettle();
      expect(find.text('You won!'), findsOneWidget);
      expect(c.state.moves, 8);
      expectAllInPlace(tester, c.state);
      for (var card = 0; card < 52; card++) {
        expect(hasTapHandler(tester, card), isFalse, reason: 'card $card');
      }
      expect(isEnabled(tester, 'Undo'), isFalse);
      expect(isEnabled(tester, 'Restart'), isFalse);

      await tester.tap(find.widgetWithText(FilledButton, 'New game'));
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
    for (final name in ['New game', 'Undo', 'Redo', 'Restart']) {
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
