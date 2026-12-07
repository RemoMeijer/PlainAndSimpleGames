import 'package:flutter/scheduler.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:plainsimplegames/games/klondike/board.dart';
import 'package:plainsimplegames/games/klondike/cascade.dart';
import 'package:plainsimplegames/games/klondike/layout.dart';
import 'package:plainsimplegames/session/win_card.dart';
import 'package:plainsimplegames/platform/sound.dart';
import 'package:plainsimplegames_core/games/klondike/options.dart';
import 'package:plainsimplegames_core/games/klondike/state.dart';

import '../../platform/fake_sound.dart';
import 'harness.dart';

const _frame = Duration(microseconds: 16667);

int get _ticking => SchedulerBinding.instance.transientCallbackCount;

/// Every card on its foundation: the board the cascade starts from.
final _won = KlondikeState(
  piles: [
    const [],
    const [],
    for (var suit = 0; suit < 4; suit++)
      List.unmodifiable([
        for (var rank = 0; rank < 13; rank++) suit * 13 + rank,
      ]),
    for (var c = 0; c < columnCount; c++) const <int>[],
  ],
  down: List.filled(columnCount, 0),
  draw: DrawCount.one,
  recycles: 0,
  fan: 0,
  moves: 0,
);

const _board = Size(360, 700);

/// A cascade of [seed] after [frames] frames of 1/60 s.
CascadeFlight _flown(int seed, int frames) {
  final flight = CascadeFlight(
    _won,
    layout(_won, _board, deck: DeckSide.right),
    _board,
    seed,
  );
  for (var f = 0; f < frames; f++) {
    flight.advance(_frame * f);
  }
  return flight;
}

Cascade _cascade(WidgetTester tester) => tester
    .widgetList<CustomPaint>(find.byType(CustomPaint))
    .map((p) => p.foregroundPainter)
    .whereType<CascadePainter>()
    .single
    .cascade;

/// Opacity of the win card.
double _winOpacity(WidgetTester tester) => tester
    .widget<Opacity>(
      find.ancestor(of: find.byType(WinCard), matching: find.byType(Opacity)),
    )
    .opacity;

void main() {
  group('the flight', () {
    test('sends the kings first, from the rightmost foundation leftward', () {
      final flight = _flown(1, 1);
      expect(flight.order.take(5), [
        card('Ks'),
        card('Kh'),
        card('Kd'),
        card('Kc'),
        card('Qs'),
      ]);
      expect(flight.order.toSet(), hasLength(52));
      expect(flight.launched, 1);
      expect(
        flight.at(0),
        layout(
          _won,
          _board,
          deck: DeckSide.right,
        ).cards[card('Ks')]!.rect.topLeft,
        reason: 'it leaves from the top of its foundation',
      );
    });

    test('sends a card every 125 ms', () {
      expect(_flown(1, 8).launched, 1, reason: '7 frames: 117 ms');
      expect(_flown(1, 9).launched, 2, reason: '8 frames: 133 ms');
    });

    test('is the same for a seed at a given frame, and differs by seed', () {
      final a = _flown(7, 200), b = _flown(7, 200), c = _flown(8, 200);
      expect(a.launched, greaterThan(10));
      for (var i = 0; i < a.launched; i++) {
        expect(a.at(i), b.at(i));
      }
      expect([
        for (var i = 0; i < a.launched; i++) a.at(i),
      ], isNot([for (var i = 0; i < a.launched; i++) c.at(i)]));
    });

    test('bounces on the floor and ends when every card has left', () {
      final l = layout(_won, _board, deck: DeckSide.right);
      final floor =
          _board.height - l.cardSize.height - 6 * l.cardSize.width / 48;
      final flight = CascadeFlight(_won, l, _board, 3);
      var frame = 0, hard = 0;
      while (!flight.done) {
        hard += flight.advance(_frame * frame++);
        for (var i = 0; i < flight.launched; i++) {
          expect(flight.at(i).dy, lessThanOrEqualTo(floor));
        }
      }
      expect(hard, greaterThan(0));
      expect(frame, lessThan(60 * 20));
    });
  });

  test('the card atlas stays within 4096 px a side, at the screen\'s density if it can', () {
    // A phone: 48 pt cards, 8 cells of 72 × 92 pt across, 7 down, at 3×.
    expect(atlasScale(const Size(576, 644), 3), 3);
    // 130 pt cards (a 12.9" iPad's size, in portrait): 154 × 208 pt cells; a dense Android
    // tablet with cards that large at 3×.
    const tablet = Size(8 * 154, 7 * 208);
    expect(atlasScale(tablet, 3), lessThan(3));
    expect(tablet.longestSide * atlasScale(tablet, 3), maxTextureSide);
  });

  test('the trail covers the same time at 60 and 120 Hz', () {
    final l = layout(_won, _board, deck: DeckSide.right);
    // Runs the cascade at [hz] until [until]; returns the flight and when it was done.
    (CascadeFlight, Duration?) run(int hz, Duration until) {
      final flight = CascadeFlight(_won, l, _board, 3);
      final step = Duration(microseconds: 1000000 ~/ hz);
      Duration? doneAt;
      for (var t = Duration.zero; t <= until; t += step) {
        flight.advance(t);
        if (doneAt == null && flight.done) doneAt = t;
      }
      return (flight, doneAt);
    }

    final (a, doneA) = run(60, const Duration(seconds: 30));
    final (b, doneB) = run(120, const Duration(seconds: 30));
    expect(doneA, isNotNull);
    expect(doneB, isNotNull);
    expect((doneA! - doneB!).abs(), lessThan(const Duration(milliseconds: 80)));
    // The first card has flown 0.4 s at 0.4 s: about 12 positions of trail, at either rate.
    final (c, _) = run(60, const Duration(milliseconds: 400));
    final (d, _) = run(120, const Duration(milliseconds: 400));
    expect(c.trailShowing(0), inInclusiveRange(11, 13));
    expect(d.trailShowing(0), inInclusiveRange(11, 13));
    expect(a.launched, b.launched);
  });

  group('on the screen', () {
    testWidgets(
      'starts once the last card is home and stops when it ends, every card gone',
      (tester) async {
        await pumpScreen(tester, rules: TestRules(startState: nearWon));
        await tapCard(tester, card('Qd'));
        await pumpFinish(tester);
        expectAllInPlace(tester, _won);
        expect(_ticking, greaterThan(0));

        await tester.pump();
        expect(find.byKey(ValueKey(card('Ks'))), findsNothing);
        expect(find.byKey(ValueKey(card('Kh'))), findsOneWidget);

        await tester.pump(const Duration(milliseconds: 50));
        expect(_cascade(tester).hasAtlas, isTrue, reason: 'painting it');
        await tester.pumpAndSettle();
        expect(_ticking, 0);
        expect(_cascade(tester).hasAtlas, isFalse, reason: 'over: freed');
        expect(_winOpacity(tester), 1);
        for (var c = 0; c < 52; c++) {
          expect(find.byKey(ValueKey(c)), findsNothing);
        }
      },
    );

    testWidgets(
      'a tap stops it where it is and shows the win card at once, with "place"',
      (tester) async {
        final sound = FakeSound();
        await pumpScreen(
          tester,
          sound: sound,
          rules: TestRules(startState: nearWon),
        );
        await tapCard(tester, card('Qd'));
        await pumpFinish(tester);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));
        expect(find.byType(WinCard), findsNothing);
        sound.played.clear();

        await tester.tapAt(const Offset(180, 600));
        await tester.pump();
        expect(_ticking, 0);
        expect(_winOpacity(tester), 1);
        expect(sound.played, [SoundEffect.place]);
        // Five cards had left; the rest stay on their foundations.
        final left = tester
            .widget<KlondikeBoard>(find.byType(KlondikeBoard))
            .cascade!
            .hidden
            .value;
        expect(left, hasLength(5));
        expect(left.where(isBuilt), isEmpty);
        await tester.pump(const Duration(seconds: 1));
        expect(_ticking, 0);
      },
    );

    testWidgets(
      'a skipped cascade keeps its atlas until a new game clears it',
      (tester) async {
        await pumpScreen(tester, rules: TestRules(startState: nearWon));
        await tapCard(tester, card('Qd'));
        await pumpFinish(tester);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));
        final cascade = _cascade(tester);
        await tester.tapAt(const Offset(180, 600));
        await tester.pump();
        expect(cascade.hasAtlas, isTrue);

        await tester.tap(find.text('DEAL AGAIN'));
        await tester.pump(const Duration(seconds: 1));
        expect(cascade.flight, isNull);
        expect(cascade.hasAtlas, isFalse);
      },
    );

    testWidgets('hard bounces tap the "win" clip, at most every 60 ms', (
      tester,
    ) async {
      final sound = FakeSound();
      await pumpScreen(
        tester,
        sound: sound,
        rules: TestRules(startState: nearWon),
      );
      await tapCard(tester, card('Qd'));
      await pumpFinish(tester);
      sound.played.clear();
      final times = <int>[];
      for (var ms = 0; ms < 4000; ms += 10) {
        await tester.pump(const Duration(milliseconds: 10));
        while (times.length < sound.played.where(_isWin).length) {
          times.add(ms);
        }
      }
      expect(times.length, greaterThan(5));
      for (var i = 1; i < times.length; i++) {
        expect(times[i] - times[i - 1], greaterThanOrEqualTo(60));
      }
      await tester.pumpAndSettle();
    });

    testWidgets('with reduced motion there is no cascade: the card at once', (
      tester,
    ) async {
      await pumpScreen(
        tester,
        rules: TestRules(startState: nearWon),
        reduceMotion: true,
      );
      await tapCard(tester, card('Qd'));
      await tester.pump();
      expect(_ticking, 0);
      expect(_winOpacity(tester), 1);
      expectAllInPlace(tester, _won);
    });
  });
}

bool _isWin(SoundEffect effect) => effect == SoundEffect.win;
