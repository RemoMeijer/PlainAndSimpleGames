import 'package:material_ui/material_ui.dart';

import 'app.dart';
import 'platform/storage.dart';
import 'session/settings.dart';

Future<void> main() async {
  // Needed before using a platform channel ahead of runApp.
  WidgetsFlutterBinding.ensureInitialized();
  final storage = await AppStorage.open();
  final settings = await SettingsController.load(storage);
  runApp(PlainSimpleGamesApp(storage: storage, settings: settings));
}
