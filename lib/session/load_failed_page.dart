import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../l10n/app_localizations.dart';
import '../platform/sound.dart';
import '../retro/chip_button.dart';
import '../retro/message_page.dart';
import 'sound_effects.dart';

/// The page a game shows when it cannot be loaded (see [SessionHost]): the empty table, a short
/// message and the Home chip. Every game shows the same page.
class LoadFailedPage extends StatelessWidget {
  const LoadFailedPage({super.key, required this.sound});

  final SoundEffects sound;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return RetroPressSound(
      onPress: () => sound.play(SoundEffect.press),
      child: RetroMessagePage(
        message: l10n.sessionLoadFailed,
        action: RetroChipButton(
          semanticLabel: l10n.sessionHome,
          label: l10n.sessionHome,
          icon: const Icon(Icons.home_outlined),
          onPressed: () => unawaited(Navigator.maybePop(context)),
        ),
      ),
    );
  }
}
