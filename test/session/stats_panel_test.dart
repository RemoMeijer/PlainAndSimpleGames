import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:plainsimplegames/l10n/app_localizations.dart';
import 'package:plainsimplegames/retro/chip_button.dart';
import 'package:plainsimplegames/session/confirm_card.dart';
import 'package:plainsimplegames/session/stats_panel.dart';
import 'package:plainsimplegames_core/engine/rules.dart';
import 'package:plainsimplegames_core/engine/stats.dart';

// The statistics panel of docs/look.md §8.8 for any game: a made-up game with two blocks,
// A (3 played, 1 won, best 1:05) and B (nothing yet).

/// The made-up game's stats, as a controller would hold them.
class _Stats {
  _Stats({bool empty = false})
    : value = empty
          ? const Stats()
          : const Stats()
                .record('test', 'a', result: Outcome.won, timeMs: 65000)
                .record('test', 'a', result: Outcome.lost)
                .record('test', 'a', result: Outcome.lost);

  Stats value;
}

final _sections = [
  const StatsSection(heading: 'Block A', game: 'test', key: 'a'),
  const StatsSection(heading: 'Block B', game: 'test', key: 'b'),
];

/// Pumps a screen with nothing on it and opens the panel over it.
Future<void> _pump(
  WidgetTester tester, {
  _Stats? stats,
  List<StatsSection>? sections,
  List<String>? pressed,
  bool reduceMotion = false,
  double textScale = 1,
  Size screen = const Size(360, 780),
}) async {
  tester.view
    ..physicalSize = screen * 3
    ..devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  final state = stats ?? _Stats();
  late BuildContext context;
  await tester.pumpWidget(
    MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(
          disableAnimations: reduceMotion,
          textScaler: TextScaler.linear(textScale),
        ),
        child: child!,
      ),
      home: Builder(
        builder: (c) {
          context = c;
          return const SizedBox();
        },
      ),
    ),
  );
  unawaited(
    showStatsPanel(
      context,
      title: 'Game',
      resetMessage: 'Everything goes back to zero.',
      sections: sections ?? _sections,
      read: () => state.value,
      reset: () => state.value = state.value.clear('test'),
      onPress: pressed == null ? null : () => pressed.add('press'),
    ),
  );
  await tester.pumpAndSettle();
}

Finder chip(String label) => find.byWidgetPredicate(
  (widget) => widget is RetroChipButton && widget.semanticLabel == label,
);

bool isEnabled(WidgetTester tester, String label) =>
    tester.widget<RetroChipButton>(chip(label)).onPressed != null;

void main() {
  testWidgets('shows a block per section with the numbers', (tester) async {
    await _pump(tester);
    expect(find.text('BLOCK A'), findsOneWidget);
    expect(find.text('BLOCK B'), findsOneWidget);
    expect(find.text('3'), findsOneWidget, reason: 'played');
    expect(find.text('33%'), findsOneWidget);
    expect(find.text('1:05'), findsOneWidget);
    expect(find.text('–'), findsNWidgets(2), reason: 'block B: rate, best');
  });

  testWidgets('by default a block has a Best time row and no Drawn row', (
    tester,
  ) async {
    await _pump(tester);
    expect(find.text('BEST TIME'), findsNWidgets(2));
    expect(find.text('DRAWN'), findsNothing);
  });

  testWidgets(
    'a game that can draw has a Drawn row; one without best times has no Best time row',
    (tester) async {
      final stats = _Stats(empty: true)
        ..value = const Stats()
            .record('test', 'c', result: Outcome.won, timeMs: 5000)
            .record('test', 'c', result: Outcome.drawn)
            .record('test', 'c', result: Outcome.drawn)
            .record('test', 'c', result: Outcome.lost);
      await _pump(
        tester,
        stats: stats,
        sections: [
          const StatsSection(
            heading: 'Level 3',
            game: 'test',
            key: 'c',
            canDraw: true,
            keepsBestTime: false,
          ),
        ],
      );
      final tops = [
        for (final row in ['PLAYED', 'WON', 'DRAWN', 'WIN RATE'])
          tester.getTopLeft(find.text(row)).dy,
      ];
      for (var i = 1; i < tops.length; i++) {
        expect(tops[i], greaterThan(tops[i - 1]), reason: 'rows in this order');
      }
      expect(find.text('4'), findsOneWidget, reason: 'played');
      expect(find.text('2'), findsOneWidget, reason: 'drawn');
      expect(find.text('25%'), findsOneWidget, reason: 'won / played');
      expect(find.text('BEST TIME'), findsNothing);
      expect(find.text('0:05'), findsNothing);
    },
  );

  testWidgets('large text, sideways: no overflow, it scrolls', (tester) async {
    await _pump(tester, textScale: 2, screen: const Size(780, 360));
    expect(tester.takeException(), isNull);
    expect(find.byType(SingleChildScrollView), findsOneWidget);
    expect(
      tester.getRect(find.byType(StatsPanel)).height,
      lessThanOrEqualTo(360),
    );
  });

  testWidgets('confirming Reset clears every block, panel stays open', (
    tester,
  ) async {
    final stats = _Stats();
    await _pump(tester, stats: stats);
    await tester.tap(chip('Reset statistics'));
    await tester.pumpAndSettle();
    expect(find.text('EVERYTHING GOES BACK TO ZERO.'), findsNothing);
    expect(find.text('Everything goes back to zero.'), findsOneWidget);
    expect(
      find.text('GAME'),
      findsOneWidget,
      reason: 'the question\'s caption',
    );
    await tester.tap(
      find.descendant(
        of: find.byType(ConfirmQuestion),
        matching: chip('Reset'),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(StatsPanel), findsOneWidget);
    expect(stats.value.of('test', 'a').played, 0);
    expect(find.text('0'), findsNWidgets(4));
  });

  testWidgets(
    'Reset sits beside Close and asks first; Cancel keeps the numbers',
    (tester) async {
      final stats = _Stats();
      await _pump(tester, stats: stats);
      final reset = tester.getRect(chip('Reset statistics'));
      final close = tester.getRect(chip('Close'));
      expect(reset.center.dy, close.center.dy, reason: 'one row');
      expect(reset.right, lessThan(close.left));

      await tester.tap(chip('Reset statistics'));
      await tester.pumpAndSettle();
      // Asked on the panel's own card: no second card, and the stats make way for the question.
      expect(find.text('Reset statistics?'), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(StatsPanel),
          matching: find.byType(ConfirmQuestion),
        ),
        findsOneWidget,
      );
      expect(find.byType(ConfirmCard), findsNothing);
      expect(find.text('PLAYED'), findsNothing);
      await tester.tap(chip('Cancel'));
      await tester.pumpAndSettle();
      expect(find.byType(ConfirmQuestion), findsNothing);
      expect(find.text('PLAYED'), findsNWidgets(2));
      expect(find.byType(StatsPanel), findsOneWidget);
      expect(stats.value.of('test', 'a').played, 3);
      expect(find.text('33%'), findsOneWidget);
    },
  );

  testWidgets('with nothing recorded, Reset is faded and does nothing', (
    tester,
  ) async {
    await _pump(tester, stats: _Stats(empty: true));
    expect(isEnabled(tester, 'Reset statistics'), isFalse);
    await tester.tap(chip('Reset statistics'));
    await tester.pumpAndSettle();
    expect(find.byType(ConfirmQuestion), findsNothing);
  });

  testWidgets('back or a tap outside turns the card back to the stats, kept', (
    tester,
  ) async {
    final stats = _Stats();
    await _pump(tester, stats: stats);
    for (final answer in ['back', 'outside']) {
      await tester.tap(chip('Reset statistics'));
      await tester.pumpAndSettle();
      expect(find.byType(ConfirmQuestion), findsOneWidget);
      if (answer == 'back') {
        await tester.binding.handlePopRoute();
      } else {
        await tester.tapAt(const Offset(4, 4));
      }
      await tester.pumpAndSettle();
      expect(find.byType(ConfirmQuestion), findsNothing, reason: answer);
      expect(
        find.byType(StatsPanel),
        findsOneWidget,
        reason: '$answer: still open',
      );
      expect(find.text('33%'), findsOneWidget, reason: answer);
      expect(stats.value.of('test', 'a').played, 3, reason: answer);
    }
  });

  testWidgets(
    'its chips and the Reset question\'s chips press with the sound',
    (tester) async {
      final pressed = <String>[];
      await _pump(tester, pressed: pressed);
      await tester.tap(chip('Reset statistics'));
      await tester.pumpAndSettle();
      expect(pressed, hasLength(1), reason: 'Reset, in the panel');
      await tester.tap(chip('Cancel'));
      await tester.pumpAndSettle();
      expect(pressed, hasLength(2));
    },
  );

  testWidgets(
    'the Reset question at large text, sideways: no overflow, it scrolls',
    (tester) async {
      await _pump(tester, textScale: 2, screen: const Size(780, 300));
      await tester.tap(chip('Reset statistics'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(
        find.descendant(
          of: find.byType(ConfirmQuestion),
          matching: find.byType(SingleChildScrollView),
        ),
        findsOneWidget,
      );
      expect(
        tester.getRect(find.byType(StatsPanel)).height,
        lessThanOrEqualTo(300),
      );
    },
  );

  testWidgets(
    'the card turns in 160 ms: the fade and the new height together',
    (tester) async {
      await _pump(tester);
      final before = tester.getRect(find.byType(StatsPanel)).height;
      await tester.tap(chip('Reset statistics'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 80));
      final midway = tester.getRect(find.byType(StatsPanel)).height;
      expect(midway, lessThan(before), reason: 'already easing while it fades');
      await tester.pump(StatsPanel.turnDuration);
      final done = tester.getRect(find.byType(StatsPanel)).height;
      await tester.pumpAndSettle();
      expect(tester.getRect(find.byType(StatsPanel)).height, done);
      expect(midway, greaterThan(done));
    },
  );

  testWidgets('a tap during the turn never reaches the side going out', (
    tester,
  ) async {
    final stats = _Stats();
    await _pump(tester, stats: stats);
    final close = tester.getCenter(chip('Close'));
    await tester.tap(chip('Reset statistics'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 60));
    await tester.tapAt(close);
    await tester.pumpAndSettle();
    expect(
      find.byType(StatsPanel),
      findsOneWidget,
      reason: 'Close was fading out',
    );

    // That tap landed outside the smaller question card, so it answered Cancel. Ask again.
    await tester.tap(chip('Reset statistics'));
    await tester.pumpAndSettle();

    // And after Cancel, the question's Reset chip, fading out, can't be hit.
    final reset = tester.getCenter(
      find.descendant(
        of: find.byType(ConfirmQuestion),
        matching: chip('Reset'),
      ),
    );
    await tester.tap(chip('Cancel'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 60));
    await tester.tapAt(reset);
    await tester.pumpAndSettle();
    expect(stats.value.of('test', 'a').played, 3);
  });

  testWidgets('with reduced motion the card turns at once', (tester) async {
    await _pump(tester, reduceMotion: true);
    await tester.tap(chip('Reset statistics'));
    // The next frame, with no time passing: the side going out leaves as soon as it is drawn.
    await tester.pump();
    await tester.pump();
    expect(find.byType(ConfirmQuestion), findsOneWidget);
    expect(find.text('PLAYED'), findsNothing);
  });

  testWidgets('back turns the question back, a second back closes the panel', (
    tester,
  ) async {
    await _pump(tester);
    await tester.tap(chip('Reset statistics'));
    await tester.pumpAndSettle();
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byType(StatsPanel), findsOneWidget);
    expect(find.byType(ConfirmQuestion), findsNothing);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byType(StatsPanel), findsNothing);
  });
}
