import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plainsimplegames_core/games/klondike/state.dart';

import 'harness.dart';

// Deal 6 (draw 1): 3♦ (pile 9, on a face-down card) fits on 4♠ (pile 6); 7♥ (pile 7) fits
// nowhere.

List<String> _heard(WidgetTester tester) => [
  for (final a in tester.takeAnnouncements()) a.message,
];

void main() {
  for (final reduceMotion in [false, true]) {
    testWidgets(
      'a tap announces its group once (reduced motion: $reduceMotion)',
      (tester) async {
        await pumpScreen(tester, reduceMotion: reduceMotion);
        tester.takeAnnouncements();
        await tapCard(tester, card('3d'));
        await tester.pumpAndSettle();
        final heard = _heard(tester);
        expect(heard, hasLength(1));
        expect(
          heard.single,
          startsWith('three of diamonds onto four of spades. Turned up: '),
        );
      },
    );
  }

  testWidgets('a refused tap says so, and a drag announces', (tester) async {
    final c = await pumpScreen(tester);
    tester.takeAnnouncements();
    await tapCard(tester, card('7h'));
    await tester.pumpAndSettle();
    expect(_heard(tester), ["Can't move that"]);

    final rect = shownRect(tester, card('3d'));
    final to = layoutRect(tester, c.state, card('4s')).topLeft;
    final grip = rect.topCenter + Offset(0, rect.height * 0.05);
    final gesture = await tester.startGesture(grip);
    await gesture.moveBy(const Offset(0, 30));
    await tester.pump();
    await gesture.moveTo(grip + (to - rect.topLeft) + const Offset(0, 40));
    await tester.pump();
    await gesture.up();
    await tester.pumpAndSettle();
    expect(_heard(tester).single, startsWith('three of diamonds onto four'));
  });

  testWidgets('a refused drop says so; a slide back onto its pile is silent', (
    tester,
  ) async {
    final c = await pumpScreen(tester);
    Future<void> drop(String name, int pile) async {
      final rect = shownRect(tester, card(name));
      final to = boardLayout(tester, c.state).slots[pile].topLeft;
      final grip = rect.topCenter + Offset(0, rect.height * 0.05);
      final gesture = await tester.startGesture(grip);
      await gesture.moveBy(const Offset(0, 30));
      await tester.pump();
      await gesture.moveTo(grip + (to - rect.topLeft) + const Offset(20, 20));
      await tester.pump();
      await gesture.up();
      await tester.pumpAndSettle();
    }

    tester.takeAnnouncements();
    await drop('7h', 8);
    expect(_heard(tester), ["Can't move that"]);
    await drop('7h', 7);
    expect(_heard(tester), isEmpty);
  });

  testWidgets('Undo and Deal again announce', (tester) async {
    await pumpScreen(tester);
    await tapCard(tester, card('3d'));
    await tester.pumpAndSettle();
    tester.takeAnnouncements();
    await tester.tap(chip('Undo'));
    await tester.pumpAndSettle();
    expect(_heard(tester), ['Undone']);
    await tester.tap(chip('Deal again'));
    await tester.pumpAndSettle();
    expect(_heard(tester), isEmpty, reason: 'the question is not an answer');
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(_heard(tester), isEmpty, reason: 'Cancel changes nothing');
    await tester.tap(chip('Deal again'));
    await tester.pumpAndSettle();
    await tester.tap(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.text('Deal again'),
      ),
    );
    await tester.pumpAndSettle();
    expect(_heard(tester), ['New deal']);
  });

  testWidgets('the stock announces the card it draws', (tester) async {
    final c = await pumpScreen(
      tester,
      rules: TestRules(startState: board(piles: {0: 'Ac', 1: '2c 3c'})),
    );
    tester.takeAnnouncements();
    await tapSlot(tester, c.state, stockPile);
    await tester.pumpAndSettle();
    expect(_heard(tester), ['Drew ace of clubs']);
    await tapSlot(tester, c.state, stockPile);
    await tester.pumpAndSettle();
    expect(_heard(tester), ['Waste back to the stock']);
  });

  testWidgets('the finish announces the move and the win, nothing else', (
    tester,
  ) async {
    await pumpScreen(tester, rules: TestRules(startState: nearWon));
    tester.takeAnnouncements();
    await tapCard(tester, card('Qd'));
    await pumpFinish(tester);
    expect(_heard(tester), ['queen of diamonds to the foundation. You won']);
  });
}
