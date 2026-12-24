import 'package:flutter/widgets.dart';

import 'colors.dart';
import 'grain.dart';
import 'shape.dart';
import 'surface.dart';
import 'type.dart';

/// A chip: the printed round button that lies on the table (docs/look.md §2.1, §4, §5, §10.6).
/// A face with a 3 pt edge strip and a soft shadow, an optional icon and a label in spaced small
/// caps. Pressing pushes the face down onto its edge in 90 ms; there is no ripple and no colour
/// change. The [accent] chip is the screen's one loud element (§2, rule 8).
///
/// The widget's box is the face (at least 44 × 44, the touch target); the edge strip and the
/// shadow paint below it, as the mockup's CSS `box-shadow` does.
///
/// A tap plays the "press" sound of the [RetroPressSound] above it (§10.6, §11).
class RetroChipButton extends StatefulWidget {
  const RetroChipButton({
    required this.semanticLabel,
    required this.onPressed,
    this.label,
    this.icon,
    this.accent = false,
    this.flat = false,
    this.alignStart = false,
    this.trailing,
    this.flatInk,
    this.labelPadding = padding,
    super.key,
  }) : assert(label != null || icon != null, 'a chip shows a label or an icon');

  /// What a screen reader says, from the ARB files.
  final String semanticLabel;

  /// Runs when the chip is tapped; null disables it.
  final VoidCallback? onPressed;

  /// The visible label in normal case, from the ARB files; the chip upper-cases it.
  final String? label;

  /// Shown left of the label, coloured and sized by the chip.
  final Widget? icon;

  /// `accent` face, `accent-edge` strip and `on-accent` ink instead of the paper chip.
  final bool accent;

  /// Lying flat in a hollow, as the choices not taken in a switch (§8.6): no face, edge or
  /// shadow, `chip-ink` at 70 %.
  final bool flat;

  /// Icon and label start at the chip's left padding rather than in its middle, so chips of
  /// one width stacked in a column line their icons up.
  final bool alignStart;

  /// An icon after the label, such as a › on a chip that opens something. With [alignStart] it
  /// sits at the chip's far end, so the chip then needs a bounded width.
  final Widget? trailing;

  /// The ink of a [flat] chip lying on a printed card rather than the table (the default ink,
  /// the chips', is light at night).
  final Color? flatInk;

  /// The room left and right of the label, for a chip in a row too narrow for the usual
  /// [padding].
  final double labelPadding;

  /// The press, 90 ms ease (§10.6).
  static const pressDuration = Duration(milliseconds: 90);

  /// A chip without an action fades to this, face, edge, shadow and label together (§10.6).
  static const disabledOpacity = 0.5;

  static const _iconSize = 18.0;

  /// The label's room left and right of it.
  static const padding = 16.0;
  static const _gap = 8.0;

  /// How wide a chip with an icon and [label] is at 1× text, as [build] lays it out: for a
  /// screen that sizes room for its chips before building them.
  static double widthWithLabel(String label) {
    const style = RetroType.chipLabel;
    final text = TextPainter(
      text: TextSpan(text: label.toUpperCase(), style: style),
      textDirection: TextDirection.ltr,
      maxLines: 1,
    )..layout();
    final width = text.width;
    text.dispose();
    return 2 * padding + _iconSize + _gap + style.letterSpacing! + width;
  }

  @override
  State<RetroChipButton> createState() => _RetroChipButtonState();
}

class _RetroChipButtonState extends State<RetroChipButton>
    with SingleTickerProviderStateMixin {
  late final _press = AnimationController(
    vsync: this,
    duration: RetroChipButton.pressDuration,
  );
  late final _curve = CurvedAnimation(parent: _press, curve: Curves.ease);

  @override
  void dispose() {
    _curve.dispose();
    _press.dispose();
    super.dispose();
  }

  void _setPressed(bool pressed) {
    if (MediaQuery.disableAnimationsOf(context)) {
      _press.value = pressed ? 1 : 0;
    } else if (pressed) {
      _press.forward();
    } else {
      _press.reverse();
    }
  }

  void _tap() {
    RetroPressSound.play(context);
    widget.onPressed!();
  }

  @override
  Widget build(BuildContext context) {
    final colors = RetroColors.of(context);
    final enabled = widget.onPressed != null;
    final ink = widget.accent
        ? colors.onAccent
        : widget.flat
        ? (widget.flatInk ?? colors.chipInk).withValues(alpha: 0.7)
        : colors.chipInk;
    final label = widget.label;
    final style = RetroType.chipLabel.copyWith(color: ink);
    final toEnd = widget.alignStart && widget.trailing != null;
    final content = Row(
      mainAxisSize: toEnd ? MainAxisSize.max : MainAxisSize.min,
      children: [
        if (widget.icon case final icon?)
          IconTheme.merge(
            data: IconThemeData(color: ink, size: RetroChipButton._iconSize),
            child: icon,
          ),
        if (widget.icon != null && label != null)
          const SizedBox(width: RetroChipButton._gap),
        if (label != null)
          Padding(
            // Tracking adds space after the last letter; the same on the left keeps it centred.
            padding: EdgeInsets.only(left: style.letterSpacing!),
            child: Text(label.toUpperCase(), style: style, maxLines: 1),
          ),
        if (widget.trailing case final trailing?) ...[
          if (widget.alignStart)
            const Spacer()
          else
            const SizedBox(width: RetroChipButton._gap),
          IconTheme.merge(
            data: IconThemeData(color: ink, size: RetroChipButton._iconSize),
            child: trailing,
          ),
        ],
      ],
    );
    return Semantics(
      button: true,
      enabled: enabled,
      label: widget.semanticLabel,
      onTap: enabled ? _tap : null,
      excludeSemantics: true,
      child: GestureDetector(
        // The whole box takes the tap: a flat chip paints nothing but its label, and by default
        // only what paints is hit, which left just the label's box of a switch's other choice.
        behavior: HitTestBehavior.opaque,
        onTapDown: enabled ? (_) => _setPressed(true) : null,
        onTapUp: enabled ? (_) => _setPressed(false) : null,
        onTapCancel: enabled ? () => _setPressed(false) : null,
        onTap: enabled ? _tap : null,
        // Always there, so the tree stays the same when the action comes and goes; at 1 it
        // adds no layer.
        child: Opacity(
          opacity: enabled ? 1 : RetroChipButton.disabledOpacity,
          child: CustomPaint(
            painter: widget.flat
                ? null
                : _ChipPainter(colors, widget.accent, _curve),
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                minWidth: RetroShape.minTouchTarget,
                minHeight: RetroShape.minTouchTarget,
              ),
              child: AnimatedBuilder(
                animation: _curve,
                builder: (context, child) => Transform.translate(
                  offset: Offset(0, RetroShape.edgeChip * _curve.value),
                  child: child,
                ),
                child: Padding(
                  padding: EdgeInsets.symmetric(
                    horizontal: label == null ? 0 : widget.labelPadding,
                  ),
                  child: toEnd
                      ? content
                      : Align(
                          alignment: widget.alignStart
                              ? AlignmentDirectional.centerStart
                              : Alignment.center,
                          widthFactor: 1,
                          heightFactor: 1,
                          child: content,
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

/// What pressing a chip, the Play button or a cover sounds like below this widget: the "press"
/// sound (docs/look.md §10.6, §11). The screen that owns the sounds puts it above its pressables,
/// as this layer knows no sound.
class RetroPressSound extends InheritedWidget {
  const RetroPressSound({
    required this.onPress,
    required super.child,
    super.key,
  });

  final VoidCallback onPress;

  /// Plays the press sound of the nearest [RetroPressSound] above [context], if there is one.
  static void play(BuildContext context) =>
      context.getInheritedWidgetOfExactType<RetroPressSound>()?.onPress();

  // Read at each press, never during a build: nothing depends on it.
  @override
  bool updateShouldNotify(RetroPressSound old) => false;
}

/// The chip's face, edge and shadow: `0 6 10 shadow` at rest, `0 2 4 shadow` pressed (§4.2).
class _ChipPainter extends CustomPainter {
  _ChipPainter(this.colors, this.accent, this.press)
    : _surface = _surfaces.putIfAbsent(
        (colors, accent),
        () => SurfacePaints(
          face: accent ? colors.accent : colors.chip,
          edge: accent ? colors.accentEdge : colors.chipEdge,
          edgeHeight: RetroShape.edgeChip,
          resting: [
            BoxShadow(
              color: colors.shadow,
              offset: const Offset(0, 6),
              blurRadius: 10,
            ),
          ],
          pressed: [
            BoxShadow(
              color: colors.shadow,
              offset: const Offset(0, 2),
              blurRadius: 4,
            ),
          ],
        ),
      ),
      super(repaint: Listenable.merge([press, RetroGrain.tile]));

  /// One set per token instance and variant: light and night, paper and accent.
  static final _surfaces = <(RetroColors, bool), SurfacePaints>{};

  final RetroColors colors;
  final bool accent;
  final Animation<double> press;
  final SurfacePaints _surface;

  @override
  void paint(Canvas canvas, Size size) {
    _surface.paint(
      canvas,
      RRect.fromRectAndRadius(
        Offset.zero & size,
        const Radius.circular(RetroShape.radiusChip),
      ),
      press: press.value,
    );
  }

  @override
  bool shouldRepaint(_ChipPainter old) =>
      !identical(old.colors, colors) ||
      old.accent != accent ||
      old.press != press;
}
