import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:plainsimplegames_core/games/mines/options.dart';

import '../../l10n/app_localizations.dart';
import '../../retro/chip_button.dart';
import '../../retro/colors.dart';
import '../../retro/printed_card.dart';
import '../../retro/shape.dart';
import '../../retro/type.dart';
import '../../session/confirm_card.dart';

/// The name of a board in the app's words: the preset its stats key names, or Custom.
String boardName(AppLocalizations l10n, String statsKey) => switch (statsKey) {
  'easy' => l10n.minesEasy,
  'medium' => l10n.minesMedium,
  'hard' => l10n.minesHard,
  'expert' => l10n.minesExpert,
  _ => l10n.minesCustom,
};

/// Asks for the board of new games, starting from [start], on a printed card like a
/// confirmation (look.md §8.8): the four presets, and width, height and mines within the limits
/// of docs/games/mines.md §2 for a custom size. Returns the board chosen (its `noGuess` is
/// [start]'s), or null when the player cancels. [onPress] is the screen's press sound.
///
/// A card rather than a switch in the settings menu: five choices don't fit a switch at a
/// readable size in the menu's width.
Future<MinesOptions?> pickBoard(
  BuildContext context,
  MinesOptions start, {
  VoidCallback? onPress,
}) {
  final l10n = AppLocalizations.of(context);
  final over = overScreen(context, onPress: onPress);
  return showGeneralDialog<MinesOptions>(
    context: context,
    barrierDismissible: true,
    barrierLabel: l10n.sessionCancel,
    barrierColor: const Color(0x00000000),
    transitionDuration: const Duration(milliseconds: 160),
    transitionBuilder: (context, animation, _, child) =>
        FadeTransition(opacity: animation, child: child),
    pageBuilder: (context, _, _) => over(BoardCard(start: start)),
  );
}

/// The card of [pickBoard]: a chip per preset, lit when the size is that preset's, a row of −
/// and + chips per number, Cancel and the action. Holding − or + repeats it, so a big board
/// needs no hundred taps.
class BoardCard extends StatefulWidget {
  const BoardCard({required this.start, super.key});

  final MinesOptions start;

  @override
  State<BoardCard> createState() => _BoardCardState();
}

class _BoardCardState extends State<BoardCard> {
  late int _width = widget.start.width;
  late int _height = widget.start.height;
  late int _mines = widget.start.mines;
  Timer? _repeat;

  @override
  void dispose() {
    _repeat?.cancel();
    super.dispose();
  }

  /// Keeps the mines within the new size's limit.
  void _set({int? width, int? height, int? mines}) => setState(() {
    _width = (width ?? _width).clamp(minSide, maxSide);
    _height = (height ?? _height).clamp(minSide, maxSide);
    _mines = (mines ?? _mines).clamp(1, maxMines(_width, _height));
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = RetroColors.of(context);
    final label = RetroType.chipLabel.copyWith(color: colors.ink);
    final number = RetroType.winNumber.copyWith(color: colors.ink);

    Widget step(
      IconData icon,
      String semantic,
      int by,
      void Function(int by) change,
      bool enabled,
    ) {
      return GestureDetector(
        onLongPressStart: enabled
            ? (_) {
                _repeat?.cancel();
                _repeat = Timer.periodic(
                  const Duration(milliseconds: 70),
                  (_) => change(by),
                );
              }
            : null,
        onLongPressEnd: (_) => _repeat?.cancel(),
        onLongPressCancel: () => _repeat?.cancel(),
        child: RetroChipButton(
          semanticLabel: semantic,
          icon: Icon(icon),
          onPressed: enabled ? () => change(by) : null,
        ),
      );
    }

    Widget row(
      String what,
      int value,
      int min,
      int max,
      void Function(int by) change,
    ) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      // Label and steppers each shrink at large text rather than overflow.
      child: Row(
        children: [
          Expanded(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(what.toUpperCase(), style: label),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            flex: 2,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerRight,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  step(
                    Icons.remove,
                    l10n.minesLess(what),
                    -1,
                    change,
                    value > min,
                  ),
                  SizedBox(
                    width: 52,
                    child: Text(
                      value.toString(),
                      style: number,
                      textAlign: TextAlign.center,
                    ),
                  ),
                  step(Icons.add, l10n.minesMore(what), 1, change, value < max),
                ],
              ),
            ),
          ),
        ],
      ),
    );

    return Semantics(
      scopesRoute: true,
      namesRoute: true,
      explicitChildNodes: true,
      label: l10n.minesSettingBoard,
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
                      l10n.minesSettingBoard.toUpperCase(),
                      style: RetroType.winCaption.copyWith(
                        color: colors.ink.withValues(alpha: 0.55),
                      ),
                    ),
                    const SizedBox(height: 12),
                    // Two by two, every chip one width, so the presets line up.
                    for (final (r, pair) in [
                      presets.sublist(0, 2),
                      presets.sublist(2),
                    ].indexed) ...[
                      if (r > 0) const SizedBox(height: 8),
                      Row(
                        children: [
                          for (final (i, (key, width, height, mines))
                              in pair.indexed) ...[
                            if (i > 0) const SizedBox(width: 8),
                            Expanded(
                              // Fills its half; at large text it shrinks instead of overflowing.
                              child: LayoutBuilder(
                                builder: (context, box) => FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: ConstrainedBox(
                                    constraints: BoxConstraints(
                                      minWidth: box.maxWidth,
                                    ),
                                    child: RetroChipButton(
                                      semanticLabel: l10n.minesPresetLabel(
                                        boardName(l10n, key),
                                        width,
                                        height,
                                        mines,
                                      ),
                                      label: boardName(l10n, key),
                                      accent:
                                          (_width, _height, _mines) ==
                                          (width, height, mines),
                                      onPressed: () => _set(
                                        width: width,
                                        height: height,
                                        mines: mines,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ],
                    const SizedBox(height: 12),
                    row(
                      l10n.minesWidth,
                      _width,
                      minSide,
                      maxSide,
                      (by) => _set(width: _width + by),
                    ),
                    row(
                      l10n.minesHeight,
                      _height,
                      minSide,
                      maxSide,
                      (by) => _set(height: _height + by),
                    ),
                    row(
                      l10n.minesMines,
                      _mines,
                      1,
                      math.max(1, maxMines(_width, _height)),
                      (by) => _set(mines: _mines + by),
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
                        // Shrinks at large text rather than overflow the card.
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          child: RetroChipButton(
                            semanticLabel: l10n.minesCustomDone,
                            label: l10n.minesCustomDone,
                            accent: true,
                            onPressed: () => Navigator.pop(
                              context,
                              MinesOptions(
                                width: _width,
                                height: _height,
                                mines: _mines,
                                noGuess: widget.start.noGuess,
                              ),
                            ),
                          ),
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
