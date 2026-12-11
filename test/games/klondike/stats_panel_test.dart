import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:plainsimplegames/session/confirm_card.dart';
import 'package:plainsimplegames/session/stats_panel.dart';
import 'package:plainsimplegames/session/stats.dart';
import 'package:plainsimplegames_core/engine/rules.dart';

import 'harness.dart';

/// Stats as `stats.json` would hold them: Draw 1 with 3 played, 1 won, best 1:05; no Draw 3.
Future<StatsController> _stats(WidgetTester tester) async {
  final storage = tempStorage();
  await tester.runAsync(
    () => storage.writeJson('stats.json', {
      'klondike': {
        'draw1': {'played': 3, 'won': 1, 'bestMs': 65000},
      },
    }),
  );
  return (await tester.runAsync(() => StatsController.load(storage)))!;
}

Future<void> _open(WidgetTester tester) async {
  await tester.tap(chip('Statistics'));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('Statistics opens the panel with the numbers; back closes it', (
    tester,
  ) async {
    await pumpScreen(tester, stats: await _stats(tester), overHome: true);
    await _open(tester);

    expect(find.byType(StatsPanel), findsOneWidget);
    expect(find.text('DRAW 1'), findsOneWidget);
    expect(find.text('DRAW 3'), findsOneWidget);
    expect(find.text('3'), findsOneWidget, reason: 'played');
    expect(find.text('33%'), findsOneWidget);
    expect(find.text('1:05'), findsOneWidget);
    // Draw 3 has nothing: no wins, no best time, and no win rate; played and won are 0.
    expect(find.text('–'), findsNWidgets(2));
    expect(find.text('0'), findsNWidgets(2));

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byType(StatsPanel), findsNothing);
    expect(find.text(homeText), findsNothing, reason: 'still on the game');
  });

  testWidgets(
    'the Close chip closes it, and a reopened panel reads fresh stats',
    (tester) async {
      final stats = await _stats(tester);
      await pumpScreen(tester, stats: stats);
      await _open(tester);
      await tester.tap(chip('Close'));
      await tester.pumpAndSettle();
      expect(find.byType(StatsPanel), findsNothing);

      stats.record('klondike', 'draw3', result: Outcome.won, timeMs: 4000);
      await _open(tester);
      expect(find.text('100%'), findsOneWidget);
      expect(find.text('0:04'), findsOneWidget);
    },
  );

  testWidgets(
    'confirming Reset clears both draw modes and shows the zeros at once',
    (tester) async {
      final stats = await _stats(tester);
      stats.record('klondike', 'draw3', result: Outcome.lost);
      await pumpScreen(tester, stats: stats);
      await _open(tester);

      await tester.tap(chip('Reset statistics'));
      await tester.pumpAndSettle();
      await tester.tap(
        find.descendant(
          of: find.byType(ConfirmQuestion),
          matching: chip('Reset'),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(ConfirmQuestion), findsNothing);
      expect(
        find.byType(StatsPanel),
        findsOneWidget,
        reason: 'the panel stays open',
      );
      expect(stats.stats.of('klondike', 'draw1').played, 0);
      expect(stats.stats.of('klondike', 'draw3').played, 0);
      expect(find.text('0'), findsNWidgets(4));
      expect(find.text('–'), findsNWidgets(4));
    },
  );

  testWidgets('large text, sideways and at night: no overflow, it scrolls', (
    tester,
  ) async {
    await pumpScreen(
      tester,
      stats: await _stats(tester),
      textScale: 2,
      screen: const Size(780, 360),
      brightness: Brightness.dark,
    );
    expect(tester.takeException(), isNull, reason: 'the chips fit too');
    await tester.tap(chip('Statistics'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.byType(StatsPanel), findsOneWidget);
    expect(find.byType(SingleChildScrollView), findsOneWidget);
    final panel = tester.getRect(find.byType(StatsPanel));
    expect(panel.height, lessThanOrEqualTo(360));
    await tester.tap(chip('Close'));
    await tester.pumpAndSettle();
    expect(find.byType(StatsPanel), findsNothing);
  });
}
