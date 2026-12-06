import 'package:material_ui/material_ui.dart';

import 'app.dart';
import 'platform/storage.dart';
import 'session/settings.dart';
import 'session/sound_effects.dart';
import 'session/stats.dart';
import 'shell/font_licence.dart';
import 'shell/startup_failed_app.dart';

Future<void> main() async {
  // Needed before using a platform channel ahead of runApp.
  WidgetsFlutterBinding.ensureInitialized();
  registerFontLicence();
  runApp(await buildApp());
}

/// The app to run: the real one, or a plain error page when the storage cannot be opened, so
/// that startup never ends before `runApp` and leaves the launch screen up. Loading settings
/// and stats cannot fail: an unreadable file gives defaults (see `readOrReport`).
Future<Widget> buildApp({
  Future<AppStorage> Function() open = AppStorage.open,
}) async {
  final AppStorage storage;
  try {
    storage = await open();
  } catch (error, stack) {
    FlutterError.reportError(
      FlutterErrorDetails(
        exception: error,
        stack: stack,
        library: 'startup',
        context: ErrorDescription('while opening the app storage'),
      ),
    );
    return const StartupFailedApp();
  }
  final settings = await SettingsController.load(storage);
  final stats = await StatsController.load(storage);
  return PlainSimpleGamesApp(
    storage: storage,
    settings: settings,
    stats: stats,
    sound: SoundEffects(settings),
  );
}
