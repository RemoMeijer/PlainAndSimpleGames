import 'package:flutter/widgets.dart';

import '../../l10n/app_localizations.dart';
import '../../retro/colors.dart';
import '../../session/game_title.dart';

/// Solitaire's title and, under it, the move count (look.md §5, §8.1).
class KlondikeHud extends StatelessWidget {
  const KlondikeHud({required this.moves, required this.colors, super.key});

  final String moves;
  final RetroColors colors;

  /// How tall the title and count are with [scaler], the system text scale.
  static double heightFor(TextScaler scaler) => GameTitle.heightFor(scaler);

  @override
  Widget build(BuildContext context) => GameTitle(
    title: AppLocalizations.of(context).klondikeTitle,
    status: moves,
    color: colors.hud,
    statusColor: colors.hudSoft,
  );
}
