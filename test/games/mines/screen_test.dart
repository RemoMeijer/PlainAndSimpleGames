import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:plainsimplegames/games/mines/screen.dart';
import 'package:plainsimplegames/l10n/app_localizations.dart';
import 'package:plainsimplegames/platform/storage.dart';
import 'package:plainsimplegames/retro/chip_button.dart';
import 'package:plainsimplegames/session/session_controller.dart';
import 'package:plainsimplegames/session/settings.dart';
import 'package:plainsimplegames/platform/sound.dart';
import 'package:plainsimplegames/session/sound_effects.dart';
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
  double textScale = 1,
  MinesOptions? options,
}) async {
  tester.view
    ..physicalSize = screen
    ..devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final storage = AppStorage(Directory.systemTemp.createTempSync('mines'));
  addTearDown(() => storage.directory.deleteSync(recursive: true));
  final settings = (await tester.runAsync(
    () => SettingsController.load(storage),
  ))!;
  final rules = _DealtRules();
  if (options != null) settings.setOptions(rules, options);
  final controller = SessionController(
    rules,
    newOptions: () => settings.optionsFor(rules),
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

  testWidgets('the settings rows set the options of the next game', (
    tester,
  ) async {
    final (game, settings) = await _pump(tester);
    MinesOptions now() => settings.optionsFor(game.rules);
    Future<void> openBoardCard(String name) async {
      await tester.tap(
        _chip('Board: $name. Choose another, from the next game'),
      );
      await tester.pumpAndSettle();
    }

    await tester.tap(_chip('Settings'));
    await tester.pumpAndSettle();

    await openBoardCard('Easy');
    await tester.tap(_chip('Medium: 16 by 16, 40 mines'));
    await tester.pump();
    await tester.tap(_chip('Use this board'));
    await tester.pumpAndSettle();
    expect((now().width, now().height, now().mines), (16, 16, 40));
    await tester.tap(_chip('No guessing off, from the next game'));
    await tester.pump();
    expect(now().noGuess, isFalse);
    // The game on the table keeps its options.
    expect(game.state.width, 9);

    await openBoardCard('Medium');
    await tester.tap(_chip('More: Width'));
    await tester.tap(_chip('Less: Height'));
    await tester.pump();
    await tester.tap(_chip('Use this board'));
    await tester.pumpAndSettle();
    expect(
      (now().width, now().height, now().mines, now().noGuess),
      (17, 15, 40, false),
    );
    expect(game.rules.statsKey(now()), 'custom');

    // Cancel changes nothing.
    await openBoardCard('Custom');
    await tester.tap(_chip('Easy: 9 by 9, 10 mines'));
    await tester.tap(_chip('Cancel'));
    await tester.pumpAndSettle();
    expect(now().width, 17);

    // The next game is dealt with the new options.
    await tester.tap(_chip('Settings'));
    await tester.pumpAndSettle();
    await tester.tap(_chip('New game'));
    await tester.pumpAndSettle();
    expect((game.state.width, game.state.height), (17, 15));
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
    await tester.tap(
      _chip('Board: Custom. Choose another, from the next game'),
    );
    await tester.pumpAndSettle();
    bool enabled(String label) =>
        tester.widget<RetroChipButton>(_chip(label)).onPressed != null;
    expect(enabled('More: Mines'), isFalse);
    expect(enabled('Less: Width'), isFalse);
    // A row more allows a mine more; taking the row off again takes the mine back off.
    for (final label in ['More: Height', 'More: Mines', 'Less: Height']) {
      await tester.tap(_chip(label));
      await tester.pump();
    }
    expect(enabled('Less: Height'), isFalse);
    await tester.tap(_chip('Use this board'));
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
        await tester.tap(
          _chip('Board: Expert. Choose another, from the next game'),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(_chip('Use this board').hitTestable(), findsOneWidget);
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
}
