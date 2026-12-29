import 'dart:async';

import 'package:flutter/widgets.dart';

import '../retro/chip_button.dart';
import '../retro/colors.dart';
import '../retro/grain.dart';
import '../retro/shape.dart';
import '../retro/surface.dart';
import '../retro/type.dart';

/// Something on the home screen that is pressed to open a game: the Play button or a cover
/// (docs/look.md §10.6). Pressing pushes it down onto its edge; the action runs 110 ms after
/// the tap so the press is seen, or at once with reduced motion (§10.9). A tap plays the "press"
/// sound of the [RetroPressSound] above it.
class Pressable extends StatefulWidget {
  const Pressable({
    required this.semanticLabel,
    required this.pressDuration,
    required this.onPressed,
    required this.builder,
    super.key,
  });

  /// What a screen reader says, from the ARB files.
  final String semanticLabel;
  final Duration pressDuration;
  final VoidCallback onPressed;

  /// Builds the pressed thing from the press, 0 (resting) to 1 (pushed onto its edge).
  final Widget Function(Animation<double> press) builder;

  /// 90 ms for Play, 120 ms for a cover (§10.6).
  static const playPressDuration = Duration(milliseconds: 90);
  static const coverPressDuration = Duration(milliseconds: 120);

  /// Navigation runs this long after the press (§10.6).
  static const actionDelay = Duration(milliseconds: 110);

  @override
  State<Pressable> createState() => _PressableState();
}

class _PressableState extends State<Pressable>
    with SingleTickerProviderStateMixin {
  late final _press = AnimationController(
    vsync: this,
    duration: widget.pressDuration,
  );
  late final _curve = CurvedAnimation(parent: _press, curve: Curves.ease);
  Timer? _action;

  @override
  void dispose() {
    _action?.cancel();
    _curve.dispose();
    _press.dispose();
    super.dispose();
  }

  bool get _reducedMotion => MediaQuery.disableAnimationsOf(context);

  void _setPressed(bool pressed) {
    if (_reducedMotion) {
      _press.value = pressed ? 1 : 0;
    } else if (pressed) {
      unawaited(_press.forward());
    } else {
      unawaited(_press.reverse());
    }
  }

  /// A finger lifted: the press goes all the way down before it comes back. In the pager a tap
  /// under 100 ms reports down and up together, and turning back at once would show nothing.
  void _release() {
    if (_reducedMotion) {
      _press.value = 0;
      return;
    }
    // A new press or dispose cancels the forward run, and this never fires.
    unawaited(
      _press.forward().then((_) {
        if (mounted) unawaited(_press.reverse());
      }),
    );
  }

  void _tap() {
    RetroPressSound.play(context);
    if (_reducedMotion) {
      widget.onPressed();
    } else {
      _action?.cancel();
      _action = Timer(Pressable.actionDelay, widget.onPressed);
    }
  }

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: widget.semanticLabel,
    onTap: () {
      RetroPressSound.play(context);
      widget.onPressed();
    },
    excludeSemantics: true,
    child: GestureDetector(
      onTapDown: (_) => _setPressed(true),
      onTapUp: (_) => _release(),
      onTapCancel: () => _setPressed(false),
      onTap: _tap,
      child: widget.builder(_curve),
    ),
  );
}

/// The home screen's one accent element (§7.3): 62 pt tall, radius 16, a 5 pt `accent-edge`
/// strip, "PLAY" in `on-accent`. It fills the width its parent gives it.
class PlayButton extends StatelessWidget {
  const PlayButton({
    required this.label,
    required this.semanticLabel,
    required this.onPressed,
    super.key,
  });

  /// In normal case, from the ARB files; the button upper-cases it.
  final String label;
  final String semanticLabel;
  final VoidCallback onPressed;

  static const height = 62.0;

  @override
  Widget build(BuildContext context) {
    final colors = RetroColors.of(context);
    final style = RetroType.playButton.copyWith(color: colors.onAccent);
    return Pressable(
      semanticLabel: semanticLabel,
      pressDuration: Pressable.playPressDuration,
      onPressed: onPressed,
      builder: (press) => CustomPaint(
        painter: _PlayPainter(colors, press),
        child: SizedBox(
          height: height,
          child: AnimatedBuilder(
            animation: press,
            builder: (context, child) => Transform.translate(
              offset: Offset(0, RetroShape.edgePlayButton * press.value),
              child: child,
            ),
            child: Center(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Padding(
                  // Tracking adds space after the last letter; the same on the left keeps it
                  // centred.
                  padding: EdgeInsets.only(left: style.letterSpacing!),
                  child: Text(label.toUpperCase(), style: style, maxLines: 1),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Play's face, edge and shadow: `0 12 20 shadow` + `0 0 30 glow` at rest, `0 3 6 shadow`
/// pressed (§4.2).
class _PlayPainter extends CustomPainter {
  _PlayPainter(this.colors, this.press)
    : _surface = _surfaces.putIfAbsent(
        colors,
        () => SurfacePaints(
          face: colors.accent,
          edge: colors.accentEdge,
          edgeHeight: RetroShape.edgePlayButton,
          resting: [
            BoxShadow(
              color: colors.shadow,
              offset: const Offset(0, 12),
              blurRadius: 20,
            ),
            BoxShadow(color: colors.glow, blurRadius: 30),
          ],
          pressed: [
            BoxShadow(
              color: colors.shadow,
              offset: const Offset(0, 3),
              blurRadius: 6,
            ),
          ],
        ),
      ),
      super(repaint: Listenable.merge([press, RetroGrain.tile]));

  /// One set per token instance: light and night.
  static final _surfaces = <RetroColors, SurfacePaints>{};

  final RetroColors colors;
  final Animation<double> press;
  final SurfacePaints _surface;

  @override
  void paint(Canvas canvas, Size size) {
    _surface.paint(
      canvas,
      RRect.fromRectAndRadius(
        Offset.zero & size,
        const Radius.circular(RetroShape.radiusChip + 4),
      ),
      press: press.value,
    );
  }

  @override
  bool shouldRepaint(_PlayPainter old) =>
      !identical(old.colors, colors) || old.press != press;
}
