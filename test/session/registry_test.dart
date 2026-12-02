import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plainsimplegames/l10n/app_localizations.dart';
import 'package:plainsimplegames/platform/storage.dart';
import 'package:plainsimplegames/registry.dart';
import 'package:plainsimplegames/retro/colors.dart';
import 'package:plainsimplegames/retro/cover.dart';
import 'package:plainsimplegames/retro/theme.dart';
import 'package:plainsimplegames/session/session_controller.dart';
import 'package:plainsimplegames/session/settings.dart';
import 'package:plainsimplegames/session/sound_effects.dart';
import 'package:plainsimplegames/session/stats.dart';
import 'package:plainsimplegames_core/engine/rules.dart';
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

/// A stand-in for a game screen: shows nothing, keeps what it was given.
class _TestScreen extends StatelessWidget {
  const _TestScreen(this.controller, this.settings, this.sound);

  final _Klondike controller;
  final SettingsController settings;
  final SoundEffects sound;

  @override
  Widget build(BuildContext context) => const SizedBox();
}

/// Typed only as the registry's lists type their entries, which erases the type arguments.
final List<GameEntry<Object?, Object?, Object?, Object?>> _erased = [
  GameEntry<KlondikeOptions, KlondikeDeal, KlondikeState, KlondikeMove>(
    const KlondikeRules(),
    _TestScreen.new,
    title: (l10n) => 'Klondike',
    cover: (context) => _art,
  ),
];

final _art = CoverArt(
  face: const Color(0xFF000001),
  edge: const Color(0xFF000002),
  circle: const Color(0xFF000003),
  title: const Color(0xFF000004),
  line: const Color(0xFF000005),
  glow: const Color(0x00000000),
  subtitle: 'Fake subtitle',
  players: 'Fake players',
  drawing: (canvas, circle) {},
);

/// The least a screen needs around it; the loading page (a Scaffold) needs a text direction.
Widget _ltr(Widget child) =>
    Directionality(textDirection: TextDirection.ltr, child: child);

_Klondike _shownController(WidgetTester tester) =>
    tester.widget<_TestScreen>(find.byType(_TestScreen)).controller;

void main() {
  test(
    'game ids are unique across both lists: saves and stats are keyed by id',
    () {
      final ids = [
        for (final entry in [...games, ...debugGames]) entry.id,
      ];
      expect(ids.toSet(), hasLength(ids.length));
    },
  );

  group('GameEntry, read through the erased list type', () {
    late AppStorage storage;
    late SettingsController settings;
    late StatsController stats;
    late SoundEffects sound;

    setUp(() async {
      storage = AppStorage(
        Directory.systemTemp.createTempSync('registry_test'),
      );
      settings = await SettingsController.load(storage);
      stats = await StatsController.load(storage);
      sound = SoundEffects(settings, FakeSound());
    });

    tearDown(() => storage.directory.deleteSync(recursive: true));

    File saveFile() => File('${storage.directory.path}/saves/klondike.json');

    /// Pumps until the opened screens show and the save of their new game is on disk.
    Future<void> loaded(WidgetTester tester) => pumpUntil(
      tester,
      () =>
          find.byType(_TestScreen).evaluate().isNotEmpty &&
          saveFile().existsSync(),
    );

    test('gives the id of its rules', () {
      expect(_erased.single.id, 'klondike');
    });

    testWidgets('gives its cover', (tester) async {
      late CoverArt cover;
      await tester.pumpWidget(
        Builder(
          builder: (context) {
            cover = _erased.single.cover(context);
            return const SizedBox();
          },
        ),
      );
      expect(cover, same(_art));
    });

    testWidgets('opens its screen on a game of its rules from the storage', (
      tester,
    ) async {
      await tester.pumpWidget(
        _ltr(_erased.single.open(storage, settings, stats, sound)),
      );
      await loaded(tester);
      final controller = _shownController(tester);
      expect(controller.rules, isA<KlondikeRules>());
      final screen = tester.widget<_TestScreen>(find.byType(_TestScreen));
      expect(screen.settings, same(settings));
      expect(screen.sound, same(sound));
      expect(controller.state.piles.expand((pile) => pile), hasLength(52));
      expect(
        (controller.started, controller.outcome),
        (false, Outcome.playing),
      );
    });

    testWidgets(
      'keeps the controller across rebuilds and disposes it with the screen',
      (tester) async {
        final entry = _erased.single;
        await tester.pumpWidget(
          _ltr(entry.open(storage, settings, stats, sound)),
        );
        await loaded(tester);
        final controller = _shownController(tester);
        controller.play([const KlondikeMove.draw()]);

        await tester.pumpWidget(
          _ltr(entry.open(storage, settings, stats, sound)),
        );
        expect(_shownController(tester), same(controller));
        expect(ChangeNotifier.debugAssertNotDisposed(controller), isTrue);

        await tester.pumpWidget(const SizedBox());
        expect(
          () => ChangeNotifier.debugAssertNotDisposed(controller),
          throwsFlutterError,
        );
        // Lets the save of the move land before the folder is deleted.
        await pumpUntil(
          tester,
          () => saveFile().readAsStringSync().contains('[['),
        );
      },
    );

    testWidgets('gives every opened screen a game of its own', (tester) async {
      final entry = _erased.single;
      await tester.pumpWidget(
        _ltr(
          Column(
            children: [
              Expanded(child: entry.open(storage, settings, stats, sound)),
              Expanded(child: entry.open(storage, settings, stats, sound)),
            ],
          ),
        ),
      );
      await pumpUntil(
        tester,
        () =>
            find.byType(_TestScreen).evaluate().length == 2 &&
            saveFile().existsSync(),
      );
      final shown = tester
          .widgetList<_TestScreen>(find.byType(_TestScreen))
          .map((screen) => screen.controller)
          .toList();
      expect(shown, hasLength(2));
      expect(shown.first, isNot(same(shown.last)));
    });

    testWidgets(
      'a game that cannot be loaded shows the error page, and Home goes back',
      (tester) async {
        // A folder where the save goes: it is there, but cannot be read as a file.
        Directory(saveFile().path).createSync(recursive: true);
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
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) =>
                        _erased.single.open(storage, settings, stats, sound),
                  ),
                ),
                child: const Text('open'),
              ),
            ),
          ),
        );
        await tester.tap(find.text('open'));
        final l10n = AppLocalizations.of(
          tester.element(find.byType(Navigator)),
        );
        final message = find.text(l10n.sessionLoadFailed);
        await pumpUntil(tester, () => message.evaluate().isNotEmpty);
        // Reported to Flutter's error reporting, which a widget test turns into this exception.
        expect(tester.takeException(), isA<FileSystemException>());
        await tester.pumpAndSettle();
        expect(message, findsOneWidget);
        expect(find.byType(_TestScreen), findsNothing);

        await tester.tap(find.bySemanticsLabel(l10n.sessionHome));
        await tester.pumpAndSettle();
        expect(find.text('open'), findsOneWidget);
        expect(find.text(l10n.sessionLoadFailed), findsNothing);
      },
    );
  });
}
