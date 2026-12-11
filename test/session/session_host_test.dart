import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:plainsimplegames/l10n/app_localizations.dart';
import 'package:plainsimplegames/platform/storage.dart';
import 'package:plainsimplegames/retro/colors.dart';
import 'package:plainsimplegames/retro/theme.dart';
import 'package:plainsimplegames/session/session_controller.dart';
import 'package:plainsimplegames/session/session_host.dart';
import 'package:plainsimplegames/session/settings.dart';
import 'package:plainsimplegames/session/sound_effects.dart';
import 'package:plainsimplegames/session/stats.dart';
import 'package:plainsimplegames_core/engine/save_codec.dart';
import 'package:plainsimplegames_core/engine/session.dart';
import 'package:plainsimplegames_core/games/klondike/deal.dart';
import 'package:plainsimplegames_core/games/klondike/move.dart';
import 'package:plainsimplegames_core/games/klondike/options.dart';
import 'package:plainsimplegames_core/games/klondike/rules.dart';
import 'package:plainsimplegames_core/games/klondike/state.dart';

import '../platform/fake_sound.dart';
import 'real_io.dart';

typedef _Klondike =
    SessionController<
      KlondikeOptions,
      KlondikeDeal,
      KlondikeState,
      KlondikeMove
    >;

const _rules = KlondikeRules();
const _draw = KlondikeMove.draw();

void main() {
  late Directory dir;
  late SettingsController settings;
  late StatsController stats;

  /// The controller the game screen was last built with; null until the save was read.
  _Klondike? shown;

  /// The storage of the app as last started: `main` makes a new one at every start.
  late AppStorage storage;

  /// The game's host on a storage of its own for [dir], as `main` makes it at every start.
  Widget host() => SessionHost(
    rules: _rules,
    storage: storage = AppStorage(dir),
    settings: settings,
    stats: stats,
    sound: SoundEffects(settings, FakeSound()),
    screen: (_Klondike controller, _, _) {
      shown = controller;
      return const SizedBox();
    },
  );

  /// The app with the game as its first page.
  Widget app() => MaterialApp(home: host());

  File saveFile() => File('${dir.path}/saves/klondike.json');

  /// The number of move groups in the save on disk, or null when there is none.
  int? groupsOnDisk() => saveFile().existsSync()
      ? ((jsonDecode(saveFile().readAsStringSync()) as Map)['groups'] as List)
            .length
      : null;

  setUp(() async {
    dir = Directory.systemTemp.createTempSync('session_host_test');
    settings = await SettingsController.load(AppStorage(dir));
    stats = await StatsController.load(AppStorage(dir));
    shown = null;
  });

  tearDown(() => dir.deleteSync(recursive: true));

  testWidgets('shows a plain page while the save is read, then the game', (
    tester,
  ) async {
    await tester.pumpWidget(app());
    expect(shown, isNull);
    expect(find.byType(Scaffold), findsOneWidget);

    await pumpUntil(tester, () => shown != null && groupsOnDisk() == 0);
    expect(find.byType(Scaffold), findsNothing);
    expect((shown!.started, shown!.canUndo), (false, false));
  });

  testWidgets(
    'a played game resumes after the app is started again, and undo works',
    (tester) async {
      // A fixed deal: the save of a fresh game of deal 4711.
      final options = _rules.defaultOptions;
      final fresh = Session(
        rules: _rules,
        options: options,
        seed: 4711,
        deal: _rules.deal(options, 4711),
      );
      saveFile()
        ..parent.createSync()
        ..writeAsStringSync(
          jsonEncode(SaveCodec(_rules).encode(fresh, elapsedMs: 0)),
        );

      await tester.pumpWidget(app());
      await pumpUntil(tester, () => shown != null);
      final first = shown!;
      expect((first.seed, first.started), (4711, false));
      first.play([_draw]);
      final afterOne = first.state;
      first.play([_draw, _draw]);
      final afterTwo = first.state;
      await pumpUntil(tester, () => groupsOnDisk() == 2);

      // The app is closed and started again on the folder. A real restart is a new process, so
      // the writes of the closed app (the controller saves once more when it is disposed) are
      // done by then; otherwise they race the new app's writes to the same temporary file.
      final closed = storage;
      await tester.pumpWidget(const SizedBox());
      var drained = false;
      // A read waits for the writes requested before it; the pumps let their fake-zone
      // continuations run.
      unawaited(
        closed
            .readJson('saves/klondike.json')
            .whenComplete(() => drained = true),
      );
      await pumpUntil(tester, () => drained);
      shown = null;
      await tester.pumpWidget(app());
      await pumpUntil(tester, () => shown != null);
      final resumed = shown!;
      expect(resumed, isNot(same(first)));
      expect((resumed.seed, resumed.started), (4711, true));
      expect(_rules.hash(resumed.state), _rules.hash(afterTwo));

      expect(resumed.undo(), isTrue);
      expect(_rules.hash(resumed.state), _rules.hash(afterOne));
      await pumpUntil(tester, () => groupsOnDisk() == 1);
    },
  );

  testWidgets('leaving before the save is read throws nothing', (tester) async {
    await tester.pumpWidget(app());
    await tester.pumpWidget(const SizedBox());
    // The new game is still saved, after the controller was disposed unseen.
    await pumpUntil(tester, () => groupsOnDisk() == 0);
    expect(shown, isNull);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a new game is dealt by the game\'s own newSeed', (tester) async {
    settings.setOptions(_rules, const KlondikeOptions(draw: DrawCount.three));
    final asked = <(DrawCount, int?)>[];
    await tester.pumpWidget(
      MaterialApp(
        home: SessionHost(
          rules: _rules,
          storage: AppStorage(dir),
          settings: settings,
          stats: stats,
          sound: SoundEffects(settings, FakeSound()),
          newSeed: (KlondikeOptions options, int? previous) {
            asked.add((options.draw, previous));
            return 777;
          },
          screen: (_Klondike controller, _, _) {
            shown = controller;
            return const SizedBox();
          },
        ),
      ),
    );
    await pumpUntil(tester, () => shown != null && groupsOnDisk() == 0);
    expect(shown!.seed, 777);
    expect(asked, [(DrawCount.three, null)]);
  });

  testWidgets('a new game starts with the stored default options', (
    tester,
  ) async {
    settings.setOptions(_rules, const KlondikeOptions(draw: DrawCount.three));
    await tester.pumpWidget(app());
    await pumpUntil(tester, () => shown != null && groupsOnDisk() == 0);
    expect(shown!.state.draw, DrawCount.three);
    expect((jsonDecode(saveFile().readAsStringSync()) as Map)['options'], {
      'draw': 3,
    });
  });

  testWidgets(
    'changing the default draw keeps the running game; the next deal uses it',
    (tester) async {
      await tester.pumpWidget(app());
      await pumpUntil(tester, () => shown != null && groupsOnDisk() == 0);
      final game = shown!;
      final before = game.state;
      expect(before.draw, DrawCount.one);

      settings.setOptions(_rules, const KlondikeOptions(draw: DrawCount.three));
      expect(game.state, same(before));
      game.play([_draw]);
      expect(game.state.piles[wastePile], hasLength(1));

      game.newGame();
      expect(game.state.draw, DrawCount.three);
      await pumpUntil(tester, () => groupsOnDisk() == 0);
    },
  );

  testWidgets('an abandoned game is recorded in the stats passed in', (
    tester,
  ) async {
    await tester.pumpWidget(app());
    await pumpUntil(tester, () => shown != null && groupsOnDisk() == 0);
    shown!
      ..play([_draw])
      ..newGame();
    // Recorded once the new deal's save has landed.
    await pumpUntil(tester, () => File('${dir.path}/stats.json').existsSync());
    expect(stats.stats.of('klondike', 'draw1'), (
      played: 1,
      won: 0,
      drawn: 0,
      bestMs: null,
    ));
  });

  testWidgets(
    'a save that cannot be read: the error is reported, the error page shows, Home goes back',
    (tester) async {
      // A folder where the save goes: it is there, but cannot be read as a file.
      Directory('${dir.path}/saves/klondike.json').createSync(recursive: true);
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: const [
            AppLocalizations.delegate,
            ...GlobalMaterialLocalizations.delegates,
          ],
          supportedLocales: AppLocalizations.supportedLocales,
          theme: retroTheme(RetroColors.light),
          home: Builder(
            builder: (context) => TextButton(
              onPressed: () =>
                  Navigator.of(context)
                      .push(MaterialPageRoute<void>(builder: (_) => host())),
              child: const Text('open'),
            ),
          ),
        ),
      );
      await tester.tap(find.text('open'));
      final l10n = AppLocalizations.of(tester.element(find.byType(Navigator)));
      final message = find.text(l10n.sessionLoadFailed);
      await pumpUntil(tester, () => message.evaluate().isNotEmpty);
      // Reported to Flutter's error reporting, which a widget test turns into this exception.
      expect(tester.takeException(), isA<FileSystemException>());
      await tester.pumpAndSettle();
      expect(message, findsOneWidget);
      expect(shown, isNull);

      await tester.tap(find.bySemanticsLabel(l10n.sessionHome));
      await tester.pumpAndSettle();
      expect(find.text('open'), findsOneWidget);
      expect(message, findsNothing);

      // The system back gesture goes back too.
      await tester.tap(find.text('open'));
      await pumpUntil(tester, () => message.evaluate().isNotEmpty);
      expect(tester.takeException(), isA<FileSystemException>());
      await tester.pumpAndSettle();
      expect(await tester.binding.handlePopRoute(), isTrue);
      await tester.pumpAndSettle();
      expect(find.text('open'), findsOneWidget);
    },
  );
}
