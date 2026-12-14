import 'package:material_ui/material_ui.dart';
import 'package:plainsimplegames_core/games/chess/options.dart';

import '../../l10n/app_localizations.dart';
import '../../retro/chip_button.dart';
import '../../retro/colors.dart';
import '../../retro/printed_card.dart';
import '../../retro/shape.dart';
import '../../retro/type.dart';
import '../../session/confirm_card.dart';

/// Asks for the bot's level of new games, starting from [start], on a printed card like
/// Minesweeper's board card (docs/games/chess.md §11): the level, a slider from 1 to 10 with a
/// − and a + chip beside it, Cancel and Apply. Returns the level chosen, or null when the
/// player cancels. [onPress] is the screen's press sound.
///
/// A card rather than a switch in the settings menu: ten choices don't fit a switch in the
/// menu's width, and the change waits for Apply, so sliding past levels asks nothing.
Future<int?> pickLevel(
  BuildContext context,
  int start, {
  VoidCallback? onPress,
}) {
  final l10n = AppLocalizations.of(context);
  final over = overScreen(context, onPress: onPress);
  return showGeneralDialog<int>(
    context: context,
    barrierDismissible: true,
    barrierLabel: l10n.sessionCancel,
    barrierColor: const Color(0x00000000),
    transitionDuration: const Duration(milliseconds: 160),
    transitionBuilder: (context, animation, _, child) =>
        FadeTransition(opacity: animation, child: child),
    pageBuilder: (context, _, _) => over(LevelCard(start: start)),
  );
}

/// The card of [pickLevel].
class LevelCard extends StatefulWidget {
  const LevelCard({required this.start, super.key});

  final int start;

  @override
  State<LevelCard> createState() => _LevelCardState();
}

class _LevelCardState extends State<LevelCard> {
  late int _level = widget.start;

  void _set(int level) =>
      setState(() => _level = level.clamp(minLevel, maxLevel));

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = RetroColors.of(context);
    final soft = colors.ink.withValues(alpha: 0.55);

    // A quiet chip for one step: flat, so the slider stays the main control. It steps from
    // the level as it is when tapped, so two taps between frames make two steps.
    Widget step(IconData icon, String semantic, int by) => RetroChipButton(
      semanticLabel: semantic,
      icon: Icon(icon),
      flat: true,
      flatInk: colors.ink,
      onPressed: (_level + by).clamp(minLevel, maxLevel) == _level + by
          ? () => _set(_level + by)
          : null,
    );

    return Semantics(
      scopesRoute: true,
      namesRoute: true,
      explicitChildNodes: true,
      label: l10n.chessSettingLevel,
      child: CustomPaint(
        painter: PrintedCardPainter(colors, radius: RetroShape.radiusLid + 2),
        child: SizedBox(
          width: ConfirmCard.width,
          child: Padding(
            padding: const EdgeInsets.all(22),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: SizedBox(
                width: ConfirmCard.width - 44,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      l10n.chessSettingLevel.toUpperCase(),
                      style: RetroType.winCaption.copyWith(color: soft),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      l10n.chessLevelNumber(_level),
                      style: RetroType.winHeadline.copyWith(color: colors.ink),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        step(Icons.remove, l10n.chessLevelLower, -1),
                        Expanded(
                          child: SliderTheme(
                            data: SliderThemeData(
                              trackHeight: 4,
                              activeTrackColor: colors.accent,
                              inactiveTrackColor: colors.paperEdge,
                              thumbColor: colors.accent,
                              overlayColor: colors.accent.withValues(
                                alpha: 0.12,
                              ),
                              showValueIndicator: ShowValueIndicator.never,
                              padding: EdgeInsets.zero,
                              tickMarkShape: SliderTickMarkShape.noTickMark,
                            ),
                            // A slider needs a Material for its ink; the card paints its own
                            // paper.
                            child: Material(
                              type: MaterialType.transparency,
                              child: Slider(
                                key: const ValueKey('chess-level-slider'),
                                value: _level.toDouble(),
                                min: minLevel.toDouble(),
                                max: maxLevel.toDouble(),
                                divisions: maxLevel - minLevel,
                                semanticFormatterCallback: (v) =>
                                    l10n.chessLevelLabel(v.round()),
                                onChanged: (v) => _set(v.round()),
                              ),
                            ),
                          ),
                        ),
                        step(Icons.add, l10n.chessLevelHigher, 1),
                      ],
                    ),
                    const SizedBox(height: 18),
                    Wrap(
                      spacing: 10,
                      runSpacing: 10,
                      alignment: WrapAlignment.center,
                      children: [
                        RetroChipButton(
                          semanticLabel: l10n.sessionCancel,
                          label: l10n.sessionCancel,
                          onPressed: () => Navigator.pop(context),
                        ),
                        RetroChipButton(
                          semanticLabel: l10n.chessLevelApply,
                          label: l10n.chessLevelApply,
                          accent: true,
                          onPressed: () => Navigator.pop(context, _level),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
