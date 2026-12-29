import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:plainsimplegames/app.dart';
import 'package:plainsimplegames/games/sudoku/cover.dart';
import 'package:plainsimplegames/platform/sound.dart';
import 'package:plainsimplegames/platform/storage.dart';
import 'package:plainsimplegames/session/session_host.dart';
import 'package:plainsimplegames/session/settings.dart';
import 'package:plainsimplegames/session/sound_effects.dart';
import 'package:plainsimplegames/session/stats.dart';
import 'package:plainsimplegames/registry.dart' as registry;
import 'package:plainsimplegames/retro/background.dart';
import 'package:plainsimplegames/retro/colors.dart';
import 'package:plainsimplegames/retro/cover.dart';
import 'package:plainsimplegames/shell/home_screen.dart';
import 'package:plainsimplegames_core/games/klondike/options.dart';
import 'package:plainsimplegames_core/games/klondike/rules.dart';

import '../platform/fake_sound.dart';
import '../session/real_io.dart';

import 'home_harness.dart';

const _entry = fakeEntry;
const _phone = phone;

final _two = [_entry('One'), _entry('Two')];

late AppStorage _storage;

Future<void> _pump(
  WidgetTester tester, {
  Entries games = const [],
  Entries debugGames = const [],
  List<registry.ComingSoonEntry>? comingSoon,
}) => pumpHome(
  tester,
  _storage,
  games: games,
  debugGames: debugGames,
  comingSoon: comingSoon,
);

/// The page the pager shows, by the Play button's screen-reader label.
Finder _play(String name) => find.bySemanticsLabel('Play $name');

/// Every game page alive, on top or not.
final _hosts = find.byWidgetPredicate(
  (widget) => widget is SessionHost,
  skipOffstage: false,
);

int get _runningAnimations => SchedulerBinding.instance.transientCallbackCount;

/// Opens the game by tapping Play and waits until its screen shows and its new deal is saved.
Future<void> _openWithPlay(WidgetTester tester, String name) async {
  await tester.tap(_play(name));
  // The action waits 110 ms so the press is seen (look.md §10.6).
  await tester.pump(const Duration(milliseconds: 110));
  await tester.pumpAndSettle();
  await pumpUntil(
    tester,
    () =>
        find.text('$name screen').evaluate().isNotEmpty &&
        File('${_storage.directory.path}/saves/klondike.json').existsSync(),
  );
}

void main() {
  late SemanticsHandle semantics;

  setUp(() {
    _storage = AppStorage(Directory.systemTemp.createTempSync('home_test'));
  });

  tearDown(() => _storage.directory.deleteSync(recursive: true));

  testWidgets('the app starts on the home screen', (tester) async {
    _phone(tester);
    final settings = await tester.runAsync(
      () => SettingsController.load(_storage),
    );
    final stats = await tester.runAsync(() => StatsController.load(_storage));
    await tester.pumpWidget(
      PlainSimpleGamesApp(
        storage: _storage,
        settings: settings!,
        stats: stats!,
        sound: SoundEffects(settings, FakeSound()),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(HomeScreen), findsOneWidget);
    expect(find.text('PLAIN & SIMPLE'), findsOneWidget);
    expect(find.text('GAMES'), findsOneWidget);
    expect(find.text('NO ADS · NO TRACKING · NO NETWORK'), findsOneWidget);
  });

  testWidgets('the games and then the debug games show as covers, in order', (
    tester,
  ) async {
    await _pump(tester, games: [_entry('One')], debugGames: [_entry('Two')]);
    expect(find.byType(RetroCover), findsOneWidget);
    expect(find.text('ONE'), findsOneWidget);
    expect(find.text('ONE SUBTITLE'), findsOneWidget);
    expect(find.text('ONE PLAYERS'), findsOneWidget);
    expect(find.text('Nº 1'), findsOneWidget);
    expect(find.text('PLAY'), findsOneWidget);

    await tester.drag(find.byType(PageView), const Offset(-300, 0));
    await tester.pumpAndSettle();
    expect(find.text('TWO'), findsOneWidget);
    expect(find.text('Nº 2'), findsOneWidget);
    expect(find.text('ONE'), findsNothing);
  });

  group('a game that is not out yet', () {
    // No game is "coming soon" today; Sudoku's cover stands in for the next one.
    final soon = [
      registry.ComingSoonEntry(
        title: (l10n) => l10n.sudokuTitle,
        cover: sudokuCover,
      ),
    ];
    Future<void> pumpSudoku(WidgetTester tester, {Entries? debug}) => _pump(
      tester,
      games: [_entry('Solitaire')],
      debugGames: debug ?? const [],
      comingSoon: soon,
    );

    Future<void> showSudoku(WidgetTester tester) async {
      await tester.drag(find.byType(PageView), const Offset(-300, 0));
      await tester.pumpAndSettle();
    }

    testWidgets('has a cover after the games, in release and in debug', (
      tester,
    ) async {
      await pumpSudoku(tester);
      expect(find.text('SOLITAIRE'), findsOneWidget);
      await showSudoku(tester);
      expect(find.text('SUDOKU'), findsOneWidget);
      expect(find.text('Nº 2'), findsOneWidget);
      expect(find.text('SOLITAIRE'), findsNothing);
    });

    testWidgets('comes after the debug games too', (tester) async {
      await pumpSudoku(tester, debug: [_entry('Debug')]);
      await showSudoku(tester);
      expect(find.text('DEBUG'), findsOneWidget);
      await showSudoku(tester);
      expect(find.text('SUDOKU'), findsOneWidget);
      expect(find.text('Nº 3'), findsOneWidget);
    });

    testWidgets('shows Coming soon, not Play, and opens nothing', (
      tester,
    ) async {
      semantics = tester.ensureSemantics();
      await pumpSudoku(tester);
      expect(find.text('PLAY'), findsOneWidget);
      expect(find.bySemanticsLabel(RegExp('^Cover 2 of 2')), findsOneWidget);
      await showSudoku(tester);
      expect(find.text('PLAY'), findsNothing);
      expect(find.text('COMING SOON'), findsOneWidget);
      expect(find.bySemanticsLabel('Sudoku, coming soon'), findsOneWidget);

      await tester.tap(find.byType(RetroCover));
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pumpAndSettle();
      expect(find.byType(HomeScreen), findsOneWidget);
      expect(find.text('Solitaire screen'), findsNothing);
      expect(find.byType(RetroCover), findsOneWidget);
      semantics.dispose();
    });

    testWidgets('at 2x text nothing overflows', (tester) async {
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await pumpSudoku(tester);
      await showSudoku(tester);
      expect(find.text('COMING SOON'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  testWidgets('one game has a cover and no page dots', (tester) async {
    semantics = tester.ensureSemantics();
    await _pump(tester, games: [_entry('One')]);
    expect(find.byType(RetroCover), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp('^Cover ')), findsNothing);
    semantics.dispose();
  });

  testWidgets('without games there is no cover and no Play button', (
    tester,
  ) async {
    await _pump(tester);
    expect(find.text('The first game is on its way.'), findsOneWidget);
    expect(find.byType(RetroCover), findsNothing);
    expect(find.text('PLAY'), findsNothing);
  });

  testWidgets('screen-reader labels come from the ARB file', (tester) async {
    semantics = tester.ensureSemantics();
    await _pump(tester, games: _two);
    expect(
      tester.getSemantics(find.bySemanticsLabel('Plain & Simple Games')),
      matchesSemantics(label: 'Plain & Simple Games', isHeader: true),
    );
    expect(
      tester.getSemantics(find.bySemanticsLabel('One, One subtitle')),
      matchesSemantics(
        label: 'One, One subtitle',
        isButton: true,
        hasTapAction: true,
      ),
    );
    expect(
      tester.getSemantics(_play('One')),
      matchesSemantics(label: 'Play One', isButton: true, hasTapAction: true),
    );
    expect(
      tester.getSemantics(find.bySemanticsLabel('Cover 1 of 2')),
      matchesSemantics(
        label: 'Cover 1 of 2',
        isButton: true,
        hasSelectedState: true,
        isSelected: true,
        hasTapAction: true,
      ),
    );
    expect(
      tester.getSemantics(find.bySemanticsLabel('Cover 2 of 2')),
      matchesSemantics(
        label: 'Cover 2 of 2',
        isButton: true,
        hasSelectedState: true,
        hasTapAction: true,
      ),
    );
    semantics.dispose();
  });

  testWidgets('a cover follows a change of its game\'s default options', (
    tester,
  ) async {
    semantics = tester.ensureSemantics();
    await _pump(tester, games: _two);
    tester
        .widget<HomeScreen>(find.byType(HomeScreen))
        .settings
        .setOptions(
          const KlondikeRules(),
          const KlondikeOptions(draw: DrawCount.three),
        );
    await tester.pump();
    expect(find.bySemanticsLabel('One, One subtitle, draw three'), findsOne);
    semantics.dispose();
  });

  testWidgets('a dot, a swipe and the arrow keys page the covers', (
    tester,
  ) async {
    semantics = tester.ensureSemantics();
    await _pump(tester, games: _two);
    await tester.tap(find.bySemanticsLabel('Cover 2 of 2'));
    await tester.pumpAndSettle();
    expect(_play('Two'), findsOneWidget);

    await tester.drag(find.byType(PageView), const Offset(300, 0));
    await tester.pumpAndSettle();
    expect(_play('One'), findsOneWidget);

    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pumpAndSettle();
    expect(_play('Two'), findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
    await tester.pumpAndSettle();
    expect(_play('One'), findsOneWidget);
    semantics.dispose();
  });

  testWidgets('paging flips; pressing a cover or Play presses (look.md §10.6, '
      '§10.7)', (tester) async {
    semantics = tester.ensureSemantics();
    final sound = FakeSound();
    await pumpHome(tester, _storage, sound: sound, games: _two);
    await tester.tap(find.bySemanticsLabel('Cover 2 of 2'));
    await tester.pumpAndSettle();
    await tester.drag(find.byType(PageView), const Offset(300, 0));
    await tester.pumpAndSettle();
    expect(sound.played, [SoundEffect.flip, SoundEffect.flip]);

    sound.played.clear();
    await tester.tap(find.byType(RetroCover));
    await tester.pump();
    expect(sound.played, [
      SoundEffect.press,
    ], reason: 'at the tap, not 110 ms on');
    await tester.pump(const Duration(milliseconds: 110));
    await tester.pumpAndSettle();
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    await _openWithPlay(tester, 'One');
    expect(sound.played, [SoundEffect.press, SoundEffect.press]);
    semantics.dispose();
  });

  testWidgets('a tap too quick for the pager to report as down still shows '
      'the press (look.md §10.6)', (tester) async {
    await _pump(tester, games: _two);
    double press() =>
        tester.widget<RetroCover>(find.byType(RetroCover)).press.value;

    final finger = await tester.startGesture(
      tester.getCenter(find.byType(RetroCover)),
    );
    await tester.pump(const Duration(milliseconds: 60));
    await finger.up();
    var deepest = 0.0;
    var last = 0.0;
    for (var ms = 0; ms < 100; ms += 10) {
      await tester.pump(const Duration(milliseconds: 10));
      last = press();
      deepest = math.max(deepest, last);
    }
    expect(deepest, greaterThan(0.9));
    await tester.pumpAndSettle();
    await pumpUntil(
      tester,
      () => find.text('One screen').evaluate().isNotEmpty,
    );
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(press(), 0, reason: 'it came back up');
  });

  testWidgets('a swipe that began as a press releases the cover and opens '
      'nothing', (tester) async {
    await _pump(tester, games: _two);
    final cover = find.byType(RetroCover).first;
    final press = tester.widget<RetroCover>(cover).press;
    final finger = await tester.startGesture(tester.getCenter(cover));
    await tester.pump(const Duration(milliseconds: 130));
    await tester.pump(const Duration(milliseconds: 60));
    expect(press.value, greaterThan(0));
    for (var i = 0; i < 3; i++) {
      await finger.moveBy(const Offset(-20, 0));
    }
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    expect(press.value, 0);
    await finger.up();
    await tester.pumpAndSettle();
    expect(find.text('One screen'), findsNothing);
  });

  testWidgets('the page dots are taps of at least 44 pt in height', (
    tester,
  ) async {
    semantics = tester.ensureSemantics();
    await _pump(tester, games: _two);
    final dot = tester.getRect(find.bySemanticsLabel('Cover 1 of 2'));
    expect(dot.height, greaterThanOrEqualTo(44));
    semantics.dispose();
  });

  testWidgets('Play opens the game whose cover is shown; back returns home', (
    tester,
  ) async {
    semantics = tester.ensureSemantics();
    await _pump(tester, games: _two);
    await tester.drag(find.byType(PageView), const Offset(-300, 0));
    await tester.pumpAndSettle();
    await _openWithPlay(tester, 'Two');
    expect(find.text('One screen'), findsNothing);
    expect(find.byType(HomeScreen), findsNothing);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('Two screen'), findsNothing);
    expect(find.text('TWO'), findsOneWidget);
    semantics.dispose();
  });

  testWidgets('tapping the cover opens its game', (tester) async {
    await _pump(tester, games: [_entry('One')]);
    await tester.tap(find.byType(RetroCover));
    await tester.pump(const Duration(milliseconds: 110));
    await tester.pumpAndSettle();
    await pumpUntil(
      tester,
      () => find.text('One screen').evaluate().isNotEmpty,
    );
  });

  testWidgets('the cover and Play pressed together open the game once; '
      'after going back it opens again', (tester) async {
    await _pump(tester, games: [_entry('One')]);
    Future<void> openBoth() async {
      await tester.tap(find.byType(RetroCover));
      await tester.pump(const Duration(milliseconds: 50));
      await tester.tap(find.text('PLAY'));
      await tester.pump(const Duration(milliseconds: 110));
      await tester.pumpAndSettle();
      await pumpUntil(
        tester,
        () =>
            find.text('One screen').evaluate().isNotEmpty &&
            File('${_storage.directory.path}/saves/klondike.json').existsSync(),
      );
      expect(find.text('One screen', skipOffstage: false), findsOneWidget);
    }

    await openBoth();
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byType(HomeScreen), findsOneWidget);
    await openBoth();
  });

  testWidgets(
    'a cover pressed while the game is leaving opens nothing; once it '
    'is gone it opens again',
    (tester) async {
      await _pump(tester, games: [_entry('One')]);
      await _openWithPlay(tester, 'One');
      await tester.binding.handlePopRoute();
      // Mid exit (180 ms): the first game is still alive and saving.
      await tester.pump(const Duration(milliseconds: 20));
      await tester.tap(find.byType(RetroCover), warnIfMissed: false);
      await tester.pump(const Duration(milliseconds: 110));
      expect(_hosts, findsOneWidget);
      await tester.pumpAndSettle();
      expect(find.byType(HomeScreen), findsOneWidget);
      expect(find.text('One screen', skipOffstage: false), findsNothing);
      await tester.tap(find.byType(RetroCover));
      await tester.pump(const Duration(milliseconds: 110));
      await tester.pumpAndSettle();
      expect(_hosts, findsOneWidget);
    },
  );

  testWidgets('the game fades in over 180 ms', (tester) async {
    semantics = tester.ensureSemantics();
    await _pump(tester, games: [_entry('One')]);
    await tester.tap(_play('One'));
    // The action waits 110 ms for the press to show, then the cross-fade starts.
    await tester.pump(const Duration(milliseconds: 110));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 90));
    final fade = tester.widget<FadeTransition>(
      find
          .ancestor(
            of: find.byType(ScaleTransition),
            matching: find.byType(FadeTransition),
          )
          .first,
    );
    expect(fade.opacity.value, closeTo(0.5, 0.05));
    await tester.pumpAndSettle();
    await pumpUntil(
      tester,
      () => File('${_storage.directory.path}/saves/klondike.json').existsSync(),
    );
    semantics.dispose();
  });

  group('reduced motion', () {
    setUp(() {
      TestWidgetsFlutterBinding
          .instance
          .platformDispatcher
          .accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(
        disableAnimations: true,
      );
    });

    tearDown(
      TestWidgetsFlutterBinding
          .instance
          .platformDispatcher
          .clearAccessibilityFeaturesTestValue,
    );

    testWidgets('a dot pages at once, with nothing animating', (tester) async {
      semantics = tester.ensureSemantics();
      await _pump(tester, games: _two);
      await tester.tap(find.bySemanticsLabel('Cover 2 of 2'));
      await tester.pump();
      expect(_play('Two'), findsOneWidget);
      expect(_runningAnimations, 0);
      semantics.dispose();
    });

    testWidgets('Play opens the game at once, without a fade', (tester) async {
      semantics = tester.ensureSemantics();
      await _pump(tester, games: [_entry('One')]);
      await tester.tap(_play('One'));
      await tester.pump();
      await tester.pump();
      expect(_runningAnimations, 0);
      expect(find.byType(HomeScreen), findsNothing);
      await pumpUntil(
        tester,
        () =>
            find.text('One screen').evaluate().isNotEmpty &&
            File('${_storage.directory.path}/saves/klondike.json').existsSync(),
      );
      semantics.dispose();
    });
  });

  testWidgets('nothing ticks while the home screen is idle', (tester) async {
    semantics = tester.ensureSemantics();
    await _pump(tester, games: _two);
    expect(_runningAnimations, 0);
    await tester.tap(find.bySemanticsLabel('Cover 2 of 2'));
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 5));
    expect(_runningAnimations, 0);
    expect(tester.binding.hasScheduledFrame, isFalse);
    semantics.dispose();
  });

  group('light and night', () {
    Color dotOn(WidgetTester tester) =>
        (tester
                    .widgetList<AnimatedContainer>(
                      find.byType(AnimatedContainer),
                    )
                    .first
                    .decoration!
                as BoxDecoration)
            .color!;

    RetroColors background(WidgetTester tester) => tester
        .widgetList<CustomPaint>(find.byType(CustomPaint))
        .map((paint) => paint.painter)
        .whereType<BackgroundPainter>()
        .single
        .colors;

    testWidgets('light uses the light tokens', (tester) async {
      await _pump(tester, games: _two);
      expect(background(tester), same(RetroColors.light));
      expect(dotOn(tester), RetroColors.light.dotOn);
    });

    testWidgets('a dark system uses the night tokens', (tester) async {
      tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
      addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
      await _pump(tester, games: _two);
      expect(background(tester), same(RetroColors.night));
      expect(dotOn(tester), RetroColors.night.dotOn);
    });
  });

  testWidgets(
    'the home sets readable system bar icons (dark on the light look)',
    (tester) async {
      await _pump(tester, games: _two);
      final style = tester
          .widget<AnnotatedRegion<SystemUiOverlayStyle>>(
            find.byType(AnnotatedRegion<SystemUiOverlayStyle>).first,
          )
          .value;
      expect(style.statusBarIconBrightness, Brightness.dark);
      expect(style.systemNavigationBarIconBrightness, Brightness.dark);
    },
  );
}
