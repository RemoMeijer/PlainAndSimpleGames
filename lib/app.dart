import 'package:material_ui/material_ui.dart';

import 'l10n/app_localizations.dart';
import 'platform/storage.dart';
import 'retro/colors.dart';
import 'retro/theme.dart';
import 'session/settings.dart';
import 'session/sound_effects.dart';
import 'session/stats.dart';
import 'shell/home_screen.dart';

/// The root widget. Everything the app needs from the outside world (for now:
/// the storage folder, the settings and stats read from it, and the app's one sound player) is
/// passed in, so widget
/// tests can run without a device.
class PlainSimpleGamesApp extends StatelessWidget {
  const PlainSimpleGamesApp({
    super.key,
    required this.storage,
    required this.settings,
    required this.stats,
    required this.sound,
  });

  final AppStorage storage;

  final SettingsController settings;

  final StatsController stats;

  final SoundEffects sound;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      onGenerateTitle: (context) => AppLocalizations.of(context).shellAppTitle,
      // Not AppLocalizations.localizationsDelegates: that generated list still
      // uses the deprecated flutter_localizations delegates. material_ui's list
      // has the same three (Material, Cupertino, Widgets), non-deprecated.
      localizationsDelegates: const [
        AppLocalizations.delegate,
        ...GlobalMaterialLocalizations.delegates,
      ],
      supportedLocales: AppLocalizations.supportedLocales,
      theme: retroTheme(RetroColors.light),
      darkTheme: retroTheme(RetroColors.night),
      home: HomeScreen(
        storage: storage,
        settings: settings,
        stats: stats,
        sound: sound,
      ),
    );
  }
}
