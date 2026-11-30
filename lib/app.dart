import 'package:material_ui/material_ui.dart';

import 'l10n/app_localizations.dart';
import 'platform/storage.dart';
import 'shell/home_screen.dart';

/// The root widget. Everything the app needs from the outside world (for now:
/// the storage folder) is passed in, so widget tests can run without a device.
class PlainSimpleGamesApp extends StatelessWidget {
  const PlainSimpleGamesApp({super.key, required this.storage});

  final AppStorage storage;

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
      // A plain placeholder theme until the retro theme (lib/retro/) exists.
      theme: ThemeData(colorSchemeSeed: const Color(0xFF2E7D32)),
      darkTheme: ThemeData(
        colorSchemeSeed: const Color(0xFF2E7D32),
        brightness: Brightness.dark,
      ),
      home: HomeScreen(storage: storage),
    );
  }
}
