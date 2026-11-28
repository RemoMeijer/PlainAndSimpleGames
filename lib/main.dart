import 'package:material_ui/material_ui.dart';

import 'app.dart';
import 'platform/storage.dart';

Future<void> main() async {
  // Needed before using a platform channel ahead of runApp.
  WidgetsFlutterBinding.ensureInitialized();
  final storage = await AppStorage.open();
  runApp(PlainSimpleGamesApp(storage: storage));
}
