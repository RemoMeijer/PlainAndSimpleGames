import 'package:flutter/widgets.dart';
import 'package:plainsimplegames_core/games/mines/options.dart';

import '../../l10n/app_localizations.dart';
import '../../retro/colors.dart';
import '../../retro/cover_art.dart';

/// A placeholder cover for Minesweeper while it is in `debugGames`: the `ms-*` colours and an
/// empty circle. The real Nº 3 cover (docs/look.md §7.2) comes with #118.
CoverArt minesCover(BuildContext context, MinesOptions options) {
  final colors = RetroColors.of(context);
  final l10n = AppLocalizations.of(context);
  return _covers.putIfAbsent(
    (colors, l10n),
    () => CoverArt(
      face: colors.msCover,
      edge: colors.msCoverEdge,
      circle: colors.msCircle,
      title: colors.msTitle,
      line: colors.msLine,
      glow: colors.glow,
      subtitle: l10n.minesCoverSubtitle,
      players: l10n.minesCoverPlayers,
      drawing: (canvas, circle) {},
    ),
  );
}

final _covers = <(RetroColors, AppLocalizations), CoverArt>{};
