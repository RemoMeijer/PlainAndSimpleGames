import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:plainsimplegames/l10n/app_localizations.dart';
import 'package:plainsimplegames/platform/storage.dart';
import 'package:plainsimplegames/registry.dart';
import 'package:plainsimplegames/retro/colors.dart';
import 'package:plainsimplegames/retro/cover_art.dart';
import 'package:plainsimplegames/session/settings.dart';
import 'package:plainsimplegames/session/sound_effects.dart';
import 'package:plainsimplegames/session/stats.dart';
import 'package:plainsimplegames/shell/home_screen.dart';
import 'package:plainsimplegames_core/games/klondike/deal.dart';
import 'package:plainsimplegames_core/games/klondike/move.dart';
import 'package:plainsimplegames_core/games/klondike/options.dart';
import 'package:plainsimplegames_core/games/klondike/rules.dart';
import 'package:plainsimplegames_core/games/klondike/state.dart';

import '../platform/fake_sound.dart';

typedef Entries = List<GameEntry<Object?, Object?, Object?, Object?>>;

/// A game whose screen and cover show its [name].
GameEntry<Object?, Object?, Object?, Object?> fakeEntry(String name) {
  final covers = <(RetroColors, DrawCount), CoverArt>{};
  return GameEntry<KlondikeOptions, KlondikeDeal, KlondikeState, KlondikeMove>(
    const KlondikeRules(),
    (controller, settings, sound) => Text('$name screen'),
    title: (l10n) => name,
    // One instance per token set and draw count, as a game hands them out.
    cover: (context, options) => covers.putIfAbsent(
      (RetroColors.of(context), options.draw),
      () => CoverArt(
        face: RetroColors.of(context).solCover,
        edge: RetroColors.of(context).solCoverEdge,
        circle: RetroColors.of(context).solCircle,
        title: RetroColors.of(context).solTitle,
        line: RetroColors.of(context).solLine,
        glow: RetroColors.of(context).glow,
        subtitle: switch (options.draw) {
          DrawCount.one => '$name subtitle',
          DrawCount.three => '$name subtitle, draw three',
        },
        players: '$name players',
        drawing: (canvas, circle) {},
      ),
    ),
  );
}

/// The sheet's 390 × 844 pt phone, with [top] and [bottom] safe-area insets.
void phone(WidgetTester tester, {double top = 0, double bottom = 0}) {
  tester.view
    ..physicalSize = const Size(390, 844)
    ..devicePixelRatio = 1
    ..padding = FakeViewPadding(top: top, bottom: bottom);
  addTearDown(tester.view.reset);
}

/// Shows the home screen with [games] and [debugGames] on [phone] and lets it settle. Its
/// sounds go to [sound].
Future<void> pumpHome(
  WidgetTester tester,
  AppStorage storage, {
  FakeSound? sound,
  Entries games = const [],
  Entries debugGames = const [],
  List<ComingSoonEntry>? comingSoon,
  double top = 0,
  double bottom = 0,
}) async {
  phone(tester, top: top, bottom: bottom);
  final settings = await tester.runAsync(
    () => SettingsController.load(storage),
  );
  final stats = await tester.runAsync(() => StatsController.load(storage));
  await tester.pumpWidget(
    MaterialApp(
      localizationsDelegates: const [
        AppLocalizations.delegate,
        ...GlobalMaterialLocalizations.delegates,
      ],
      supportedLocales: AppLocalizations.supportedLocales,
      home: HomeScreen(
        storage: storage,
        settings: settings!,
        stats: stats!,
        sound: SoundEffects(settings, sound ?? FakeSound()),
        games: games,
        debugGames: debugGames,
        comingSoon: comingSoon ?? const [],
      ),
    ),
  );
  await tester.pumpAndSettle();
}
