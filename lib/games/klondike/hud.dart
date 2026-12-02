import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';
import '../../retro/colors.dart';
import '../../retro/type.dart';

/// The screen title and, 5 pt under it, the move count (look.md §5, §8.1), centred.
class KlondikeHud extends StatelessWidget {
  const KlondikeHud({required this.moves, required this.colors, super.key});

  final String moves;
  final RetroColors colors;

  /// The line height of both labels, as a multiple of the font size: fixed, so the screen
  /// knows the title's height before laying it out (it grows the top bar for large text).
  static const _lineHeight = 1.4;
  static const _gap = 5.0;

  /// How tall the title and count are with [scaler], the system text scale.
  static double heightFor(TextScaler scaler) =>
      scaler.scale(RetroType.screenTitle.fontSize!) * _lineHeight +
      _gap +
      scaler.scale(RetroType.moveCount.fontSize!) * _lineHeight;

  @override
  Widget build(BuildContext context) {
    final title = RetroType.screenTitle.copyWith(
      color: colors.hud,
      height: _lineHeight,
    );
    final count = RetroType.moveCount.copyWith(
      color: colors.hudSoft,
      height: _lineHeight,
    );
    // Tracking adds space after the last letter; the same on the left keeps the label centred.
    Widget label(String text, TextStyle style) => Padding(
      padding: EdgeInsets.only(left: style.letterSpacing!),
      child: Text(text.toUpperCase(), style: style, maxLines: 1),
    );
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        label(AppLocalizations.of(context).klondikeTitle, title),
        const SizedBox(height: _gap),
        label(moves, count),
      ],
    );
  }
}
