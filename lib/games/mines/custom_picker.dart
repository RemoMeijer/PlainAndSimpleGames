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

/// Asks for a custom board, starting from [start]: width, height and mines within the limits of
/// docs/games/mines.md §2, on a printed card like a confirmation (look.md §8.8). Returns the
/// board chosen (its `noGuess` is [start]'s), or null when the player cancels. [onPress] is the
/// screen's press sound.
Future<MinesOptions?> pickCustomBoard(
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
    pageBuilder: (context, _, _) => over(CustomBoardCard(start: start)),
  );
}

/// The card of [pickCustomBoard]: a row of − and + chips per number, Cancel and the action.
/// Holding a chip repeats it, so a big board needs no hundred taps.
class CustomBoardCard extends StatefulWidget {
  const CustomBoardCard({required this.start, super.key});

  final MinesOptions start;

  @override
  State<CustomBoardCard> createState() => _CustomBoardCardState();
}

class _CustomBoardCardState extends State<CustomBoardCard> {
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
            ? (_) => _repeat = Timer.periodic(
                const Duration(milliseconds: 70),
                (_) => change(by),
              )
            : null,
        onLongPressEnd: (_) => _repeat?.cancel(),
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
      child: Row(
        children: [
          Expanded(child: Text(what.toUpperCase(), style: label)),
          step(Icons.remove, l10n.minesLess(what), -1, change, value > min),
          SizedBox(
            width: 52,
            child: Text('$value', style: number, textAlign: TextAlign.center),
          ),
          step(Icons.add, l10n.minesMore(what), 1, change, value < max),
        ],
      ),
    );

    return Semantics(
      scopesRoute: true,
      namesRoute: true,
      explicitChildNodes: true,
      label: l10n.minesCustom,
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
                      l10n.minesCustom.toUpperCase(),
                      style: RetroType.winCaption.copyWith(
                        color: colors.ink.withValues(alpha: 0.55),
                      ),
                    ),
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
                        RetroChipButton(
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
