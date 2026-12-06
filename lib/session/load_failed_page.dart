import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../l10n/app_localizations.dart';
import '../platform/sound.dart';
import '../retro/background.dart';
import '../retro/chip_button.dart';
import '../retro/colors.dart';
import '../retro/system_bars.dart';
import '../retro/type.dart';
import 'sound_effects.dart';

/// The page a game shows when it cannot be loaded (see [SessionHost]): the empty table, a short
/// message and the Home chip. Every game shows the same page.
class LoadFailedPage extends StatelessWidget {
  const LoadFailedPage({super.key, required this.sound});

  final SoundEffects sound;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = RetroColors.of(context);
    return RetroPressSound(
      onPress: () => sound.play(SoundEffect.press),
      child: RetroSystemBars(
        child: CustomPaint(
          painter: BackgroundPainter.table(colors),
          // Not under a Material: replace the app's fallback text style (§15.1), as Home does.
          child: DefaultTextStyle(
            style: const TextStyle(fontFamily: RetroType.fontFamily),
            child: SafeArea(
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.all(32),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        l10n.sessionLoadFailed,
                        textAlign: TextAlign.center,
                        style: RetroType.screenTitle.copyWith(
                          color: colors.hud,
                        ),
                      ),
                      const SizedBox(height: 24),
                      RetroChipButton(
                        semanticLabel: l10n.sessionHome,
                        label: l10n.sessionHome,
                        icon: const Icon(Icons.home_outlined),
                        onPressed: () => unawaited(Navigator.maybePop(context)),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
