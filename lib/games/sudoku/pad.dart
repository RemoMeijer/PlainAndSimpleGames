import 'package:flutter/widgets.dart';

import '../../l10n/app_localizations.dart';
import '../../retro/chip_button.dart';
import '../../retro/colors.dart';
import '../../retro/grain.dart';
import '../../retro/shape.dart';
import '../../retro/slot.dart';
import '../../retro/type.dart';
import 'board_painter.dart';
import 'input.dart';

/// The number pad (docs/games/sudoku.md §7, look.md §13.3): keys 1–9 and Erase, each a chip at
/// least 44 pt. Upright in two rows (1–5, then 6–9 and Erase), sideways 3 × 3 with Erase under
/// them. A number on the board nine times goes faint, and still works. In Number first the
/// [picked] key is the accent chip. The [shakeKey] shakes with [shake] when a tap is refused.
class SudokuPad extends StatelessWidget {
  const SudokuPad({
    required this.counts,
    required this.onKey,
    required this.upright,
    this.picked,
    this.shakeKey,
    this.shake,
    super.key,
  });

  /// How often each number 1–9 is on the board, `counts[n - 1]`.
  final List<int> counts;
  final void Function(int key) onKey;
  final bool upright;
  final int? picked;
  final int? shakeKey;
  final Animation<double>? shake;

  static const gap = 8.0;

  /// Between rows: room for the upper key's edge strip.
  static const rowGap = 10.0;

  static const minKey = RetroShape.minTouchTarget;

  /// The tallest key sideways, so a tall rail doesn't make tall keys.
  static const maxKey = 56.0;

  /// What a faint key's numeral keeps (look.md §13.3).
  static const faint = 0.4;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final rows = upright
          ? const [
              [1, 2, 3, 4, 5],
              [6, 7, 8, 9, eraseKey],
            ]
          : const [
              [1, 2, 3],
              [4, 5, 6],
              [7, 8, 9],
              [eraseKey],
            ];
      final columns = rows.first.length;
      final width = box.maxWidth;
      final keyWidth = (width - (columns - 1) * gap) / columns;
      final room = (box.maxHeight - (rows.length - 1) * rowGap) / rows.length;
      final keyHeight = room.isFinite
          ? room.clamp(minKey, maxKey)
          : upright
          ? minKey
          : maxKey;
      final pad = Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final (i, row) in rows.indexed) ...[
            if (i > 0) const SizedBox(height: rowGap),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final (j, key) in row.indexed) ...[
                  if (j > 0) const SizedBox(width: gap),
                  _key(
                    context,
                    key,
                    // Erase alone on its row sideways spans the three columns.
                    row.length == 1 ? width : keyWidth,
                    keyHeight,
                  ),
                ],
              ],
            ),
          ],
        ],
      );
      // At large text a rail too short for 44 pt keys shrinks the pad rather than overflowing.
      return FittedBox(fit: BoxFit.scaleDown, child: pad);
    },
  );

  Widget _key(BuildContext context, int key, double width, double height) {
    final l10n = AppLocalizations.of(context);
    final colors = RetroColors.of(context);
    final lit = key == picked;
    final ink = lit ? colors.onAccent : colors.chipInk;
    final done = key != eraseKey && counts[key - 1] >= 9;
    final face = key == eraseKey
        ? Padding(
            padding: EdgeInsets.only(left: RetroType.chipLabel.letterSpacing!),
            child: Text(
              l10n.sudokuErase.toUpperCase(),
              style: RetroType.chipLabel.copyWith(color: ink),
            ),
          )
        : Text(
            // A digit is the same in every language we ship; its label comes from the ARB file.
            key.toString(),
            style: _numeral.copyWith(
              color: done ? ink.withValues(alpha: faint) : ink,
            ),
          );
    Widget chip = Semantics(
      selected: lit,
      child: RetroChipButton(
        key: ValueKey('sudoku-key-$key'),
        semanticLabel: key == eraseKey
            ? l10n.sudokuErase
            : done
            ? l10n.sudokuKeyDone(key)
            : l10n.sudokuKey(key),
        accent: lit,
        icon: SizedBox(
          width: width,
          height: height,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: FittedBox(fit: BoxFit.scaleDown, child: face),
          ),
        ),
        onPressed: () => onKey(key),
      ),
    );
    if (key == shakeKey && shake != null) {
      chip = AnimatedBuilder(
        animation: shake!,
        builder: (context, child) => Transform.translate(
          offset: Offset(shakeOffset(shake!.value), 0),
          child: child,
        ),
        child: chip,
      );
    }
    return chip;
  }

  /// Numerals Nunito 800 at 22 (look.md §13.3); unlike the board's, they follow the system
  /// text size, shrinking to the key.
  static const _numeral = TextStyle(
    fontFamily: RetroType.fontFamily,
    fontSize: 22,
    fontWeight: FontWeight.w800,
    height: 1.2,
  );
}

/// One of the screen's two-way chips (docs/games/sudoku.md §7): Pen | Pencil, Cell first |
/// Number first. Two chips in a hollow, as a switch of the settings menu (look.md §8.6), but the
/// chosen one is raised in paper rather than lit in the accent: the table keeps one loud
/// element (§2, rule 8), and these two are always set. Each chip is at least 44 pt; the
/// labels shrink to the width the toggle gets, never the chips.
class SudokuToggle<T> extends StatelessWidget {
  const SudokuToggle({
    required this.value,
    required this.choices,
    required this.onChanged,
    super.key,
  });

  final T value;

  /// The two choices: value, visible label and what a screen reader says.
  final List<({T value, String label, String semanticLabel})> choices;
  final ValueChanged<T> onChanged;

  /// The hollow's room around the chips, more at the bottom for the raised chip's edge strip,
  /// as the settings menu's switches.
  static const _inset = 3.0;

  /// The hollow's height: a touch-target chip and the room around it.
  static const height =
      RetroShape.minTouchTarget + 2 * _inset + RetroShape.edgeChip;

  @override
  Widget build(BuildContext context) {
    final colors = RetroColors.of(context);
    return CustomPaint(
      painter: _HollowPainter(colors),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          _inset,
          _inset,
          _inset,
          _inset + RetroShape.edgeChip,
        ),
        child: Row(
          children: [
            for (final choice in choices)
              Expanded(
                child: LayoutBuilder(
                  builder: (context, box) {
                    final chosen = choice.value == value;
                    final style = RetroType.chipLabel.copyWith(
                      color: chosen
                          ? colors.chipInk
                          : colors.chipInk.withValues(alpha: 0.7),
                    );
                    return Semantics(
                      container: true,
                      selected: chosen,
                      inMutuallyExclusiveGroup: true,
                      child: RetroChipButton(
                        key: ValueKey(choice.value),
                        semanticLabel: choice.semanticLabel,
                        flat: !chosen,
                        icon: SizedBox(
                          width: box.maxWidth,
                          height: RetroShape.minTouchTarget,
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 6),
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Padding(
                                // Tracking adds space after the last letter; the same on the
                                // left keeps the label centred.
                                padding: EdgeInsets.only(
                                  left: style.letterSpacing!,
                                ),
                                child: Text(
                                  choice.label.toUpperCase(),
                                  style: style,
                                  maxLines: 1,
                                ),
                              ),
                            ),
                          ),
                        ),
                        onPressed: () => onChanged(choice.value),
                      ),
                    );
                  },
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// The toggle's hollow: a slot (look.md §4.2) with the chip's radius plus the inset.
class _HollowPainter extends CustomPainter {
  _HollowPainter(this.colors)
    : _fill = Paint()..color = colors.slot,
      super(repaint: RetroGrain.tile);

  final RetroColors colors;
  final Paint _fill;

  @override
  void paint(Canvas canvas, Size size) => SlotPainter.paintHollow(
    canvas,
    RRect.fromRectAndRadius(
      Offset.zero & size,
      const Radius.circular(RetroShape.radiusChip + SudokuToggle._inset),
    ),
    _fill,
  );

  @override
  bool shouldRepaint(_HollowPainter old) => !identical(old.colors, colors);
}
