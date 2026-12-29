import 'dart:io';

import 'package:flutter/scheduler.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:plainsimplegames/games/mines/board.dart';
import 'package:plainsimplegames/games/mines/screen.dart';
import 'package:plainsimplegames/l10n/app_localizations.dart';
import 'package:plainsimplegames/platform/storage.dart';
import 'package:plainsimplegames/retro/chip_button.dart';
import 'package:plainsimplegames/session/session_controller.dart';
import 'package:plainsimplegames/session/stats_panel.dart';
import 'package:plainsimplegames/session/settings_menu.dart';
import 'package:plainsimplegames/session/confirm_card.dart';
import 'package:plainsimplegames/session/settings.dart';
import 'package:plainsimplegames/platform/sound.dart';
import 'package:plainsimplegames/session/sound_effects.dart';
import 'package:plainsimplegames/session/game_title.dart';
import 'package:plainsimplegames/session/win_card.dart';
import 'package:plainsimplegames_core/engine/rules.dart';
import 'package:plainsimplegames_core/games/mines/deal.dart';
import 'package:plainsimplegames_core/games/mines/move.dart';
import 'package:plainsimplegames_core/games/mines/options.dart';
import 'package:plainsimplegames_core/games/mines/rules.dart';
import 'package:plainsimplegames_core/games/mines/state.dart';

import '../../platform/fake_sound.dart';

const _mines = MinesRules();

/// Minesweeper dealt at once, mines on the last ten cells, so a test can flag without waiting
/// for the deal in an isolate.
final class _DealtRules
    implements Rules<MinesOptions, MinesDeal, MinesState, MinesMove> {
  @override
  MinesDeal deal(MinesOptions o, int seed) => MinesDeal.placed([
    for (var i = o.width * o.height - o.mines; i < o.width * o.height; i++) i,
  ]);

  @override
  String get id => _mines.id;
  @override
  int get rulesVersion => _mines.rulesVersion;
  @override
  MinesOptions get defaultOptions => _mines.defaultOptions;
  @override
  Object? encodeOptions(MinesOptions o) => _mines.encodeOptions(o);
  @override
  MinesOptions decodeOptions(Object? json) => _mines.decodeOptions(json);
  @override
  String statsKey(MinesOptions o) => _mines.statsKey(o);
  @override
  MinesState start(MinesOptions o, MinesDeal d) => _mines.start(o, d);
  @override
  Object? encodeDeal(MinesDeal d) => _mines.encodeDeal(d);
  @override
  MinesDeal decodeDeal(Object? json) => _mines.decodeDeal(json);
  @override
  int encodeMove(MinesMove m) => _mines.encodeMove(m);
  @override
  MinesMove? decodeMove(int code) => _mines.decodeMove(code);
  @override
  bool isLegal(MinesState s, MinesMove m) => _mines.isLegal(s, m);
  @override
  MinesState apply(MinesState s, MinesMove m) => _mines.apply(s, m);
  @override
  Outcome outcome(MinesState s) => _mines.outcome(s);
  @override
  int hash(MinesState s) => _mines.hash(s);
}

Finder _chip(String label) => find.byWidgetPredicate(
  (w) => w is RetroChipButton && w.semanticLabel == label,
);

Future<(MinesController, SettingsController)> _pump(
  WidgetTester tester, {
  Size screen = const Size(390, 844),
  EdgeInsets padding = EdgeInsets.zero,
  EdgeInsets gestures = EdgeInsets.zero,
  double textScale = 1,
  MinesOptions? options,
  Rules<MinesOptions, MinesDeal, MinesState, MinesMove>? rules,
}) async {
  tester.view
    ..physicalSize = screen
    ..devicePixelRatio = 1
    ..padding = FakeViewPadding(
      left: padding.left,
      top: padding.top,
      right: padding.right,
      bottom: padding.bottom,
    )
    ..systemGestureInsets = FakeViewPadding(
      left: gestures.left,
      top: gestures.top,
      right: gestures.right,
      bottom: gestures.bottom,
    );
  addTearDown(tester.view.reset);
  final storage = AppStorage(Directory.systemTemp.createTempSync('mines'));
  addTearDown(() => storage.directory.deleteSync(recursive: true));
  final settings = (await tester.runAsync(
    () => SettingsController.load(storage),
  ))!;
  final game = rules ?? _DealtRules();
  if (options != null) settings.setOptions(game, options);
  final controller = SessionController(
    game,
    newOptions: () => settings.optionsFor(game),
    withoutCheck: (o) => MinesOptions(
      width: o.width,
      height: o.height,
      mines: o.mines,
      noGuess: false,
    ),
  );
  addTearDown(controller.dispose);
  await tester.pumpWidget(
    MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context)
            .copyWith(textScaler: TextScaler.linear(textScale)),
        child: child!,
      ),
      home: MinesScreen(
        controller,
        settings,
        SoundEffects(settings, _sound = FakeSound()),
      ),
    ),
  );
  return (controller, settings);
}

late FakeSound _sound;

/// Moves the board card's slider for [key] to [value], as a drag would.
void _slide(WidgetTester tester, String key, int value) => tester
    .widget<Slider>(find.byKey(ValueKey('mines-slider-$key')))
    .onChanged!(value.toDouble());

void _flag(MinesController game, Iterable<int> cells) =>
    game.play([for (final c in cells) MinesMove.flag(c, on: true)]);

void main() {
  testWidgets('the HUD shows mines left, below zero too, and the clock; '
      'no Undo', (tester) async {
    final (game, _) = await _pump(tester);
    expect(find.text('10 MINES LEFT · 0:00'), findsOneWidget);
    expect(_chip('Undo'), findsNothing);
    _flag(game, [0]);
    await tester.pump(const Duration(seconds: 2));
    expect(game.started, isTrue);
    expect(find.textContaining('9 MINES LEFT'), findsOneWidget);
    _flag(game, List.generate(10, (i) => i + 1));
    await tester.pump();
    expect(find.textContaining('-1 MINES LEFT'), findsOneWidget);
  });

  testWidgets('New game asks first while playing; Cancel keeps the game', (
    tester,
  ) async {
    final (game, _) = await _pump(tester);
    // A fresh game is only re-dealt: no question.
    await tester.tap(_chip('New game'));
    await tester.pumpAndSettle();
    expect(find.text('Start a new game?'), findsNothing);

    _flag(game, [0]);
    await tester.pump();
    await tester.tap(_chip('New game'));
    await tester.pumpAndSettle();
    expect(find.text('Start a new game?'), findsOneWidget);
    await tester.tap(_chip('Cancel'));
    await tester.pumpAndSettle();
    expect(game.started, isTrue);

    await tester.tap(_chip('New game'));
    await tester.pumpAndSettle();
    await tester.tap(_chip('New game').last);
    await tester.pumpAndSettle();
    expect(game.started, isFalse);
  });

  testWidgets('the flag chip turns flag mode on and off', (tester) async {
    await _pump(tester);
    bool lit() => tester.widget<RetroChipButton>(_chip('Flag mode')).accent;
    expect(lit(), isFalse);
    await tester.tap(_chip('Flag mode'));
    await tester.pump();
    expect(lit(), isTrue);
  });

  testWidgets(
    'the settings rows set the options; a board not played yet takes them at once',
    (tester) async {
      final (game, settings) = await _pump(tester);
      MinesOptions now() => settings.optionsFor(game.rules);
      Future<void> openBoardCard(String name) async {
        await tester.tap(_chip('Board: $name. Choose another'));
        await tester.pumpAndSettle();
      }

      await tester.tap(_chip('Settings'));
      await tester.pumpAndSettle();

      await openBoardCard('Easy');
      // One card at a time: the menu closes as the board card opens.
      expect(_chip('No guessing off'), findsNothing);
      await tester.tap(_chip('Medium: 16 by 16, 40 mines'));
      await tester.pump();
      await tester.tap(_chip('Apply'));
      await tester.pumpAndSettle();
      expect((now().width, now().height, now().mines), (16, 16, 40));
      await tester.tap(_chip('Settings'));
      await tester.pumpAndSettle();
      await tester.tap(_chip('No guessing off'));
      await tester.pump();
      expect(now().noGuess, isFalse);
      // Nothing was played: the board on the table took the new size at once.
      expect(game.state.width, 16);

      await openBoardCard('Medium');
      _slide(tester, 'width', 17);
      _slide(tester, 'height', 15);
      await tester.pump();
      await tester.tap(_chip('Apply'));
      await tester.pumpAndSettle();
      expect(
        (now().width, now().height, now().mines, now().noGuess),
        (17, 15, 40, false),
      );
      expect(game.rules.statsKey(now()), 'custom');

      // Cancel changes nothing.
      await tester.tap(_chip('Settings'));
      await tester.pumpAndSettle();
      await openBoardCard('Custom');
      await tester.tap(_chip('Easy: 9 by 9, 10 mines'));
      await tester.tap(_chip('Cancel'));
      await tester.pumpAndSettle();
      expect(now().width, 17);

      expect((game.state.width, game.state.height), (17, 15));
    },
  );

  testWidgets('mid-game a new setting asks first; Cancel keeps the game', (
    tester,
  ) async {
    final (game, settings) = await _pump(tester);
    _flag(game, [0]);
    await tester.pump();
    expect(game.started, isTrue);
    await tester.tap(_chip('Settings'));
    await tester.pumpAndSettle();
    await tester.tap(_chip('No guessing off'));
    await tester.pumpAndSettle();
    expect(find.text('Start a new game with these settings?'), findsOneWidget);
    await tester.tap(_chip('Cancel'));
    await tester.pumpAndSettle();
    expect(game.started, isTrue);
    expect(settings.optionsFor(game.rules).noGuess, isFalse);

    // Back to the game's own setting: saved, no question, the game goes on.
    await tester.tap(_chip('Settings'));
    await tester.pumpAndSettle();
    await tester.tap(_chip('No guessing on'));
    await tester.pumpAndSettle();
    expect(find.text('Start a new game with these settings?'), findsNothing);
    expect(game.started, isTrue);
    expect(settings.optionsFor(game.rules).noGuess, isTrue);
  });

  testWidgets('the board card keeps mines within 25 % of the board', (
    tester,
  ) async {
    final (game, settings) = await _pump(
      tester,
      options: const MinesOptions(width: 5, height: 5, mines: 6, noGuess: true),
    );
    await tester.tap(_chip('Settings'));
    await tester.pumpAndSettle();
    await tester.tap(_chip('Board: Custom. Choose another'));
    await tester.pumpAndSettle();
    Slider slider(String key) =>
        tester.widget<Slider>(find.byKey(ValueKey('mines-slider-$key')));
    expect((slider('width').min, slider('mines').max), (5.0, 6.0));
    // The small chips step one; + is off at the limit.
    bool enabled(String label) =>
        tester.widget<RetroChipButton>(_chip(label)).onPressed != null;
    expect(enabled('More: Mines'), isFalse);
    await tester.tap(_chip('More: Height'));
    await tester.pump();
    expect(slider('height').value, 6.0);
    _slide(tester, 'height', 5);
    await tester.pump();
    // A row more allows a mine more; taking the row off again takes the mine back off.
    _slide(tester, 'height', 6);
    await tester.pump();
    expect(slider('mines').max, 7.0);
    _slide(tester, 'mines', 7);
    _slide(tester, 'height', 5);
    await tester.pump();
    expect(slider('mines').value, 6.0);
    await tester.tap(_chip('Apply'));
    await tester.pumpAndSettle();
    expect(settings.optionsFor(game.rules).mines, 6);
  });

  testWidgets('the statistics have a block per board', (tester) async {
    await _pump(tester);
    await tester.tap(_chip('Statistics'));
    await tester.pumpAndSettle();
    for (final heading in ['EASY', 'MEDIUM', 'HARD', 'EXPERT', 'CUSTOM']) {
      expect(find.text(heading), findsOneWidget);
    }
  });

  for (final screen in [const Size(390, 844), const Size(844, 390)]) {
    for (final textScale in [1.0, 2.0]) {
      testWidgets('nothing overflows at $screen, ${textScale}x text', (
        tester,
      ) async {
        await _pump(
          tester,
          screen: screen,
          textScale: textScale,
          options: const MinesOptions(
            width: 30,
            height: 24,
            mines: 150,
            noGuess: true,
          ),
        );
        expect(tester.takeException(), isNull);
        expect(_chip('New game').hitTestable(), findsOneWidget);
        await tester.tap(_chip('Settings'));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        await tester.tap(_chip('Board: Expert. Choose another'));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(_chip('Apply').hitTestable(), findsOneWidget);
      });
    }
  }

  testWidgets('a move plays its sounds; a new game plays none', (tester) async {
    final (game, _) = await _pump(tester);
    _flag(game, [0]);
    await tester.pump();
    expect(_sound.played, [SoundEffect.place]);
    _sound.played.clear();
    game.newGame();
    await tester.pump();
    expect(_sound.played, isEmpty);
  });

  group('the waiting card (sheet §4.4)', () {
    const question = 'Making a fair board';
    const hint =
        'One you can solve without guessing. Big boards with many mines '
        'take longer; fewer mines are faster.';

    // The real deal runs in an isolate, which only gets on under runAsync: until then the
    // controller stays generating, as on a slow board.
    Future<MinesController> waiting(WidgetTester tester) async {
      final (game, _) = await _pump(tester, rules: _mines);
      expect(game.play([const MinesMove.reveal(40)]), isNull);
      expect(game.generating.value, isTrue);
      return game;
    }

    Future<void> dealt(WidgetTester tester, MinesController game) async {
      await tester.runAsync(() async {
        while (game.generating.value) {
          await Future<void>.delayed(const Duration(milliseconds: 5));
        }
      });
      await tester.pump();
    }

    testWidgets('shows after 0.5 s, adds its hint after 15 s and hides when '
        'the deal arrives', (tester) async {
      final game = await waiting(tester);
      await tester.pump(const Duration(milliseconds: 450));
      expect(find.text(question), findsNothing);
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.text(question), findsOneWidget);
      // The hint's room is kept, unseen, from the start: one copy, then a second one shown.
      expect(find.text(hint), findsOneWidget);
      await tester.pump(const Duration(seconds: 15));
      expect(find.text(hint), findsNWidgets(2));
      await dealt(tester, game);
      expect(find.text(question), findsNothing);
      expect(game.state.dealt, isTrue);
    });

    testWidgets('Cancel leaves the empty board', (tester) async {
      final game = await waiting(tester);
      await tester.pump(const Duration(seconds: 1));
      await tester.tap(_chip('Cancel'));
      await tester.pump();
      expect(game.generating.value, isFalse);
      expect(find.text(question), findsNothing);
      expect(game.state.dealt, isFalse);
    });

    testWidgets('Skip check (play without check) deals the same tap at once', (
      tester,
    ) async {
      final game = await waiting(tester);
      await tester.pump(const Duration(seconds: 1));
      await tester.tap(_chip('Skip check'));
      await tester.pump();
      // A new, quick deal of the same tap (its options: mines_end_to_end_test).
      expect(game.generating.value, isTrue);
      expect(find.text(question), findsNothing);
      await dealt(tester, game);
      expect(game.started, isTrue);
      // The first move is heard once, when its deal arrives: an area opens (after the chip's press).
      expect(_sound.played.where((e) => e == SoundEffect.deal), hasLength(1));
    });
  });

  testWidgets('a lost game takes no moves; New game deals without asking', (
    tester,
  ) async {
    final (game, _) = await _pump(tester);
    game.play([const MinesMove.reveal(80)]);
    await tester.pump();
    expect(game.outcome, Outcome.lost);
    final lost = game.state;
    final hud = find.textContaining('MINES LEFT');
    final status = tester.widget<Text>(hud).data;
    await tester.tap(find.byType(MinesBoard));
    await tester.longPress(find.byType(MinesBoard));
    await tester.pump(const Duration(seconds: 3));
    expect(game.state, same(lost));
    expect(tester.widget<Text>(hud).data, status);

    await tester.tap(_chip('New game'));
    await tester.pumpAndSettle();
    expect(find.text('Start a new game?'), findsNothing);
    expect(game.started, isFalse);
  });

  testWidgets('a won game shows the win card with time and board size; '
      'its New game deals', (tester) async {
    final (game, _) = await _pump(tester);
    // The mines lie on the last ten cells: the first reveal opens every other one.
    game.play([const MinesMove.reveal(0)]);
    await tester.pumpAndSettle();
    expect(game.outcome, Outcome.won);
    expect(find.text('Well played'), findsOneWidget);
    expect(find.textContaining(RegExp(r'^0 MINES LEFT')), findsOneWidget);
    expect(find.text('9 × 9'), findsOneWidget);
    expect(find.text('10 MINES'), findsOneWidget);
    expect(find.text('TIME'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.tap(_chip('New game').last);
    await tester.pumpAndSettle();
    expect(find.text('Start a new game?'), findsNothing);
    expect(game.started, isFalse);
    expect(find.text('Well played'), findsNothing);
  });

  group('on the shared game frame (look.md §8.1), as Solitaire', () {
    // Where Solitaire's screen puts the same parts at these sizes
    // (test/games/klondike/screen_pin_test.dart).
    testWidgets('upright: Home, Statistics, Settings and the title in the top '
        'bar, Flag and New game 30 pt up', (tester) async {
      await _pump(
        tester,
        screen: const Size(412, 915),
        padding: const EdgeInsets.only(top: 24, bottom: 48),
      );
      expect(
        tester.getRect(_chip('Home')),
        const Rect.fromLTRB(14, 26, 58, 70),
      );
      expect(
        tester.getRect(_chip('Statistics')),
        const Rect.fromLTRB(302, 26, 346, 70),
      );
      expect(
        tester.getRect(_chip('Settings')),
        const Rect.fromLTRB(354, 26, 398, 70),
      );
      expect(tester.getRect(find.text('MINESWEEPER')).top, 34);
      final flag = tester.getRect(_chip('Flag mode'));
      final newGame = tester.getRect(_chip('New game'));
      expect((flag.left, flag.bottom), (18, 867));
      expect((newGame.right, newGame.bottom), (394, 867));
      // The board between the top bar and the chips' reserve, 14 pt in.
      final board = tester.getRect(find.byType(MinesBoard));
      expect(board.top, greaterThanOrEqualTo(78 + 14));
      expect(board.bottom, lessThanOrEqualTo(915 - 48 - 86 + 30 - 14));
    });

    testWidgets('sideways: the rare chips at the top of the left rail, Flag at '
        'its bottom, New game and the title in the right rail', (tester) async {
      await _pump(
        tester,
        screen: const Size(844, 390),
        padding: const EdgeInsets.fromLTRB(47, 0, 47, 21),
      );
      final home = tester.getRect(_chip('Home'));
      final settings = tester.getRect(_chip('Settings'));
      final stats = tester.getRect(_chip('Statistics'));
      final flag = tester.getRect(_chip('Flag mode'));
      final newGame = tester.getRect(_chip('New game'));
      expect(home.topLeft, const Offset(59, 12));
      expect(settings.topLeft, const Offset(59, 64));
      expect(stats.topLeft, const Offset(59, 116));
      expect((flag.left, flag.bottom), (59, 357));
      expect((newGame.top, newGame.right), (12, 785));
      final title = tester.getRect(find.byType(GameTitle));
      expect(title.top, greaterThanOrEqualTo(newGame.bottom + 24));
      expect(title.center.dx, closeTo(newGame.center.dx, 1e-6));
      // The board between the rails, sized first: the rails take the width left, equally.
      final board = tester.getRect(find.byType(MinesBoard));
      expect(board.left, greaterThanOrEqualTo(home.right));
      expect(board.right, lessThanOrEqualTo(newGame.left));
      expect(board.left - 47 - 14, closeTo(844 - 47 - 14 - board.right, 1e-6));
      expect(home.width, closeTo(newGame.width, 1e-6));
    });

    testWidgets('the gesture zones at the sides stay free', (tester) async {
      await _pump(tester, gestures: const EdgeInsets.symmetric(horizontal: 30));
      final board = tester.getRect(find.byType(MinesBoard));
      expect(board.left, greaterThanOrEqualTo(30 + 14));
      expect(board.right, lessThanOrEqualTo(390 - 30 - 14));
      expect(tester.getRect(_chip('Home')).left, 30 + 14);
    });

    testWidgets('the win card lies where Solitaire\'s does; Flag and New game '
        'fade out under it', (tester) async {
      final (game, _) = await _pump(
        tester,
        screen: const Size(412, 915),
        padding: const EdgeInsets.only(top: 24, bottom: 48),
      );
      game.play([const MinesMove.reveal(0)]);
      await tester.pumpAndSettle();
      expect(tester.getRect(find.byType(WinCard)).top, closeTo(273.705, 1e-3));
      expect(_chip('Flag mode'), findsNothing);
      expect(_chip('New game'), findsOneWidget);
    });
  });

  testWidgets('nothing ticks while the board is idle: after a move and the '
      'win', (tester) async {
    final (game, _) = await _pump(tester);
    await tester.pumpAndSettle();
    expect(SchedulerBinding.instance.transientCallbackCount, 0);
    // A mine flagged (the last ten cells), then the reveal that opens all the others.
    _flag(game, [80]);
    await tester.pumpAndSettle();
    expect(SchedulerBinding.instance.transientCallbackCount, 0);
    game.play([const MinesMove.reveal(0)]);
    await tester.pump();
    expect(game.outcome, Outcome.won);
    await tester.pumpAndSettle();
    expect(SchedulerBinding.instance.transientCallbackCount, 0);
    // The clock stopped with the win: no frame comes after it.
    await tester.pump(const Duration(seconds: 3));
    expect(SchedulerBinding.instance.hasScheduledFrame, isFalse);
  });

  double zoom(WidgetTester tester) => tester
      .widget<Transform>(
        find
            .descendant(
              of: find.byType(InteractiveViewer),
              matching: find.byType(Transform),
            )
            .first,
      )
      .transform
      .getMaxScaleOnAxis();

  Future<void> pinchOpen(WidgetTester tester) async {
    final centre = tester.getCenter(find.byType(MinesBoard));
    final a = await tester.startGesture(centre - const Offset(20, 0));
    final b = await tester.startGesture(
      centre + const Offset(20, 0),
      pointer: 2,
    );
    for (var i = 0; i < 10; i++) {
      await a.moveBy(const Offset(-8, 0));
      await b.moveBy(const Offset(8, 0));
      await tester.pump();
    }
    await a.up();
    await b.up();
    await tester.pumpAndSettle();
  }

  const big = MinesOptions(width: 30, height: 16, mines: 99, noGuess: false);

  testWidgets('a new board size starts unzoomed, inside its viewport', (
    tester,
  ) async {
    final (game, settings) = await _pump(tester, options: big);
    await pinchOpen(tester);
    expect(zoom(tester), greaterThan(1));
    settings.setOptions(
      game.rules,
      const MinesOptions(width: 9, height: 9, mines: 10, noGuess: false),
    );
    game.newGame();
    await tester.pumpAndSettle();
    expect(zoom(tester), 1);
  });

  testWidgets('turning a zoomed, panned board shows it whole again', (
    tester,
  ) async {
    await _pump(tester, options: big);
    await pinchOpen(tester);
    await tester.drag(find.byType(MinesBoard), const Offset(-300, -600));
    await tester.pumpAndSettle();
    tester.view.physicalSize = const Size(844, 390);
    await tester.pumpAndSettle();
    expect(zoom(tester), 1);
    final viewport = tester.getRect(find.byType(InteractiveViewer));
    final board = tester.getRect(
      find.descendant(
        of: find.byType(MinesBoard),
        matching: find.byType(CustomPaint),
      ),
    );
    expect(viewport.expandToInclude(board), viewport);
  });

  testWidgets('a zoom survives a move, the clock and the waiting card', (
    tester,
  ) async {
    final (game, _) = await _pump(tester, options: big, rules: _mines);
    await pinchOpen(tester);
    final zoomed = zoom(tester);
    // The real deal stays in its isolate, so the card comes up.
    game.play([const MinesMove.reveal(40)]);
    await tester.pump(const Duration(seconds: 1));
    expect(find.byType(ConfirmCard), findsOneWidget);
    expect(zoom(tester), zoomed);
    await tester.runAsync(() async {
      while (game.generating.value) {
        await Future<void>.delayed(const Duration(milliseconds: 5));
      }
    });
    await tester.pump(const Duration(seconds: 2));
    expect(game.started, isTrue);
    expect(zoom(tester), zoomed);
  });

  testWidgets('the clock does not tick while the app is hidden', (
    tester,
  ) async {
    final (game, _) = await _pump(tester);
    _flag(game, [0]);
    await tester.pumpAndSettle();
    final screen = tester.element(find.byType(MinesScreen)) as StatefulElement;
    void to(List<AppLifecycleState> states) =>
        states.forEach(tester.binding.handleAppLifecycleStateChanged);
    to([AppLifecycleState.inactive, AppLifecycleState.hidden]);
    // Hidden, no frame is drawn: a tick would leave the screen waiting to be rebuilt.
    await tester.binding.delayed(const Duration(seconds: 3));
    expect(screen.dirty, isFalse);
    to([AppLifecycleState.inactive, AppLifecycleState.resumed]);
    expect(screen.dirty, isTrue, reason: 'the time shows at once');
    await tester.pump();
    await tester.binding.delayed(const Duration(seconds: 1));
    expect(screen.dirty, isTrue, reason: 'and ticks again');
    await tester.pump();
  });

  testWidgets('no panel opens over a deal, even before its card shows', (
    tester,
  ) async {
    final (game, _) = await _pump(tester, rules: _mines);
    game.play([const MinesMove.reveal(40)]);
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.byType(ConfirmCard), findsNothing);
    for (final chip in ['Statistics', 'Settings']) {
      await tester.tap(_chip(chip), warnIfMissed: false);
      await tester.pump(const Duration(milliseconds: 100));
      // Checked per tap: a second one would close the first's panel again.
      expect(find.byType(StatsPanel), findsNothing);
      expect(find.byType(SettingsMenu), findsNothing);
    }
    await tester.runAsync(() async {
      while (game.generating.value) {
        await Future<void>.delayed(const Duration(milliseconds: 5));
      }
    });
    await tester.pumpAndSettle();
    await tester.tap(_chip('Settings'));
    await tester.pumpAndSettle();
    expect(find.byType(SettingsMenu), findsOneWidget);
  });

  testWidgets('a zoom survives a win and a new game', (tester) async {
    final (game, _) = await _pump(tester, options: big);
    await pinchOpen(tester);
    final zoomed = zoom(tester);
    expect(zoomed, greaterThan(1));

    // The mines lie on the last cells: the first reveal opens every other one.
    game.play([const MinesMove.reveal(0)]);
    await tester.pumpAndSettle();
    expect(game.outcome, Outcome.won);
    expect(zoom(tester), zoomed);
    game.newGame();
    await tester.pumpAndSettle();
    expect(find.byType(WinCard), findsNothing);
    expect(zoom(tester), zoomed);
  });
}
