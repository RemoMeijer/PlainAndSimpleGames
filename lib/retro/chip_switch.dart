import 'package:flutter/widgets.dart';

import 'chip_button.dart';
import 'colors.dart';
import 'grain.dart';
import 'shape.dart';
import 'slot.dart';

/// One choice of a [RetroChipSwitch]: its [value], the label on its chip and what a screen
/// reader says, both from the ARB files.
typedef RetroSwitchChoice<T> = ({T value, String label, String semanticLabel});

/// A switch of printed chips (docs/look.md §8.6): small chips side by side in a hollow. The
/// chosen one is raised, an accent chip; the others lie flat in the hollow. Tapping one presses
/// it in, with the "press" sound, and chooses it.
class RetroChipSwitch<T> extends StatelessWidget {
  const RetroChipSwitch({
    required this.value,
    required this.choices,
    required this.onChanged,
    this.tileWidth,
    this.labelPadding = RetroChipButton.padding,
    super.key,
  });

  final T value;
  final List<RetroSwitchChoice<T>> choices;
  final ValueChanged<T> onChanged;

  /// The width of every chip, so that several switches can match; null lets each chip be as
  /// wide as its label. Tapping the chosen chip reports its value again.
  final double? tileWidth;

  /// See [RetroChipButton.labelPadding].
  final double labelPadding;

  /// The hollow's room around the chips, more at the bottom for the raised chip's edge strip.
  /// Not given by the sheet.
  static const inset = 3.0;

  @override
  Widget build(BuildContext context) => CustomPaint(
    painter: _HollowPainter(RetroColors.of(context)),
    child: Padding(
      padding: const EdgeInsets.fromLTRB(
        inset,
        inset,
        inset,
        inset + RetroShape.edgeChip,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final choice in choices)
            Semantics(
              container: true,
              selected: choice.value == value,
              inMutuallyExclusiveGroup: true,
              child: SizedBox(
                width: tileWidth,
                child: RetroChipButton(
                  key: ValueKey(choice.value),
                  semanticLabel: choice.semanticLabel,
                  label: choice.label,
                  labelPadding: labelPadding,
                  accent: choice.value == value,
                  flat: choice.value != value,
                  onPressed: () => onChanged(choice.value),
                ),
              ),
            ),
        ],
      ),
    ),
  );
}

/// The switch's hollow: a slot (§4.2) with the chip's radius plus the inset.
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
      const Radius.circular(RetroShape.radiusChip + RetroChipSwitch.inset),
    ),
    _fill,
  );

  @override
  bool shouldRepaint(_HollowPainter old) => !identical(old.colors, colors);
}
