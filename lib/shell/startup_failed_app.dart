import 'package:material_ui/material_ui.dart';

import '../l10n/app_localizations.dart';
import '../retro/colors.dart';
import '../retro/message_page.dart';
import '../retro/theme.dart';

/// The whole app when its storage cannot be opened at startup: the empty table and a short
/// message, so the launch screen never stays. There is nothing to go back to, and no game could
/// save, so no other screen is offered.
class StartupFailedApp extends StatelessWidget {
  const StartupFailedApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
    onGenerateTitle: (context) => AppLocalizations.of(context).shellAppTitle,
    localizationsDelegates: const [
      AppLocalizations.delegate,
      ...GlobalMaterialLocalizations.delegates,
    ],
    supportedLocales: AppLocalizations.supportedLocales,
    theme: retroTheme(RetroColors.light),
    darkTheme: retroTheme(RetroColors.night),
    home: Builder(
      builder: (context) => RetroMessagePage(
        message: AppLocalizations.of(context).shellStartupFailed,
      ),
    ),
  );
}
