import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:plainsimplegames/games/klondike/card_motion.dart';
import 'package:plainsimplegames/games/klondike/screen.dart';

import 'harness.dart';

// Deal 6 (draw 1): 3♦ (pile 9) fits on 4♠ (pile 6).

void main() {
  group('buttons', () {
    testWidgets(
      'there are Home, settings, Undo and Deal again; no Redo or Restart (C12)',
      (tester) async {
        await pumpScreen(tester);
        for (final name in ['Home', 'Settings', 'Undo', 'Deal again']) {
          expect(chip(name), findsOneWidget, reason: name);
        }
        for (final name in ['Redo', 'Restart', 'New game']) {
          expect(chip(name), findsNothing, reason: name);
        }
      },
    );

    testWidgets('Undo follows the game and takes the last group back', (
      tester,
    ) async {
      final c = await pumpScreen(tester);
      final start = c.state;
      expect(isEnabled(tester, 'Undo'), isFalse);

      await tapCard(tester, card('3d'));
      await tester.pumpAndSettle();
      expect(c.state.piles[6], [card('4s'), card('3d')]);
      expect(isEnabled(tester, 'Undo'), isTrue);
      expect(find.text('1 MOVE'), findsOneWidget);

      // Undo moves the cards back in one animated step, not with a jump.
      final there = shownRect(tester, card('3d'));
      await tester.tap(chip('Undo'));
      await tester.pump();
      await tester.pump(LegStyle.move.length ~/ 2);
      final back = layoutRect(tester, start, card('3d'));
      expect(shownRect(tester, card('3d')), isNot(rectMoreOrLessEquals(there)));
      expect(shownRect(tester, card('3d')), isNot(rectMoreOrLessEquals(back)));
      await tester.pumpAndSettle();
      expect(c.state, same(start));
      expect(isEnabled(tester, 'Undo'), isFalse);
      // C13: the move count goes back with the move.
      expect(find.text('0 MOVES'), findsOneWidget);
      expectAllInPlace(tester, start);
    });

    testWidgets('Deal again deals at once while the game has not started', (
      tester,
    ) async {
      final c = await pumpScreen(tester);
      await tester.tap(chip('Deal again'));
      await tester.pumpAndSettle();
      expect(find.byType(AlertDialog), findsNothing);
      expect(c.seed, 7);
      expect(rules.hash(c.state), rules.hash(dealt(7)));
      expectAllInPlace(tester, c.state);
    });

    testWidgets(
      'Deal again asks first once the game has started, even after undoing every move',
      (tester) async {
        final c = await pumpScreen(tester);
        await tapCard(tester, card('3d'));
        await tester.pumpAndSettle();
        await tester.tap(chip('Undo'));
        await tester.pumpAndSettle();

        await tester.tap(chip('Deal again'));
        await tester.pumpAndSettle();
        expect(find.text('Start a new game?'), findsOneWidget);
        await tester.tap(find.text('Cancel'));
        await tester.pumpAndSettle();
        expect(find.byType(AlertDialog), findsNothing);
        expect((c.seed, c.started), (6, true));

        await tester.tap(chip('Deal again'));
        await tester.pumpAndSettle();
        await tester.tap(
          find.descendant(
            of: find.byType(AlertDialog),
            matching: find.text('Deal again'),
          ),
        );
        await tester.pumpAndSettle();
        expect((c.seed, c.started), (7, false));
        expectAllInPlace(tester, c.state);
      },
    );

    testWidgets('Home goes back to the home screen and keeps the game', (
      tester,
    ) async {
      final c = await pumpScreen(tester, overHome: true);
      await tapCard(tester, card('3d'));
      await tester.pumpAndSettle();
      final moved = c.state;

      await tester.tap(chip('Home'));
      await tester.pumpAndSettle();
      expect(find.byType(KlondikeScreen), findsNothing);
      expect(find.text(homeText), findsOneWidget);
      expect(find.byType(AlertDialog), findsNothing);
      expect(c.state, same(moved));
    });
  });
}
