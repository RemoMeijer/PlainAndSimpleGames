import 'package:material_ui/material_ui.dart';

import '../l10n/app_localizations.dart';
import '../retro/background.dart';
import '../retro/colors.dart';
import '../retro/system_bars.dart';
import '../retro/theme.dart';
import '../retro/type.dart';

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
    home: const _StartupFailedPage(),
  );
}

class _StartupFailedPage extends StatelessWidget {
  const _StartupFailedPage();

  @override
  Widget build(BuildContext context) {
    final colors = RetroColors.of(context);
    return RetroSystemBars(
      child: CustomPaint(
        painter: BackgroundPainter.table(colors),
        // Not under a Material: replace the app's fallback text style (§15.1), as Home does.
        child: DefaultTextStyle(
          style: const TextStyle(fontFamily: RetroType.fontFamily),
          child: SafeArea(
            child: Center(
              child: Padding(
                padding: const EdgeInsets.all(32),
                child: Text(
                  AppLocalizations.of(context).shellStartupFailed,
                  textAlign: TextAlign.center,
                  style: RetroType.screenTitle.copyWith(color: colors.hud),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
