import 'package:flutter/widgets.dart';

import 'colors.dart';
import 'grain.dart';
import 'shape.dart';
import 'surface.dart';
import 'type.dart';

/// What a game brings to its cover on the home screen (docs/look.md §7.2, §13.1): its cover
/// colours, its subtitle and player tag, and its line drawing. Everything else on a cover is
/// the same for every game, and drawn by [RetroCover].
///
/// A game hands out one instance per token set and language: the cover's paints are cached
/// and it repaints by the instance's identity.
@immutable
class CoverArt {
  const CoverArt({
    required this.face,
    required this.edge,
    required this.circle,
    required this.title,
    required this.line,
    required this.glow,
    required this.subtitle,
    required this.players,
    required this.drawing,
  });

  /// The game's `cover`, `cover-edge`, `circle`, `title` and `line` tokens.
  final Color face;
  final Color edge;
  final Color circle;
  final Color title;

  /// Painted at 50 % opacity.
  final Color line;

  /// The night halo; transparent for a cover without one (§12).
  final Color glow;

  /// In normal case, from the ARB files; the cover upper-cases them.
  final String subtitle;
  final String players;

  /// Paints the game's line drawing inside the cover's big circle, whose bounds are given.
  final void Function(Canvas canvas, Rect circle) drawing;
}

/// A game's printed box lid (docs/look.md §7.2): face, 6 pt edge strip, shadow, inset rule,
/// tags, big circle with the game's drawing, title and subtitle. It is laid out at the sheet's
/// 290 × 400 and scaled as a whole to fit its parent, so the print keeps its proportions on
/// any screen.
///
/// [press] runs from 0 to 1 and pushes the lid down onto its edge (§10.6).
class RetroCover extends StatelessWidget {
  const RetroCover({
    required this.art,
    required this.title,
    required this.number,
    required this.press,
    super.key,
  });

  final CoverArt art;

  /// The game's title and its "Nº 1" tag, in normal case.
  final String title;
  final String number;
  final Animation<double> press;

  /// The sheet's cover size; every position below is given at this size.
  static const width = 290.0;
  static const height = 400.0;

  @override
  Widget build(BuildContext context) {
    final tag = RetroType.coverTag.copyWith(
      color: art.title.withValues(alpha: 0.75),
    );
    return FittedBox(
      child: SizedBox(
        width: width,
        height: height,
        child: CustomPaint(
          painter: _CoverPainter(RetroColors.of(context), art, press),
          child: AnimatedBuilder(
            animation: press,
            builder: (context, child) => Transform.translate(
              offset: Offset(0, RetroShape.edgeCover * press.value),
              child: child,
            ),
            child: Stack(
              children: [
                // The tags each keep to their half; the right one ends at x 262.
                _line(number, tag, baseline: 40, left: 28, right: width / 2),
                _line(
                  art.players,
                  tag,
                  baseline: 40,
                  left: width / 2,
                  right: 28,
                ),
                _line(
                  title,
                  RetroType.coverTitle.copyWith(color: art.title),
                  baseline: height - 82,
                ),
                _line(
                  art.subtitle,
                  RetroType.coverSubtitle.copyWith(
                    color: art.title.withValues(alpha: 0.7),
                  ),
                  baseline: height - 56,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// One line of small caps whose alphabetic baseline is at [baseline] (the sheet's y values
  /// are text baselines), between [left] and [right] (insets from the cover's sides): centred
  /// when they are equal, else against the nearer side. It shrinks rather than overflow at
  /// large text sizes.
  static Widget _line(
    String text,
    TextStyle style, {
    required double baseline,
    double left = 24,
    double right = 24,
  }) {
    final alignment = left == right
        ? Alignment.topCenter
        : (left < right ? Alignment.topLeft : Alignment.topRight);
    return Positioned(
      top: 0,
      height: height,
      left: left,
      right: right,
      child: Baseline(
        baseline: baseline,
        baselineType: TextBaseline.alphabetic,
        child: Align(
          alignment: alignment,
          heightFactor: 1,
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Padding(
              // Tracking adds space after the last letter; the same on the left keeps it
              // centred.
              padding: EdgeInsets.only(
                left: alignment == Alignment.topCenter
                    ? style.letterSpacing!
                    : 0,
              ),
              child: Text(text.toUpperCase(), style: style, maxLines: 1),
            ),
          ),
        ),
      ),
    );
  }
}

/// The lid's paints for one token set and cover art, built once.
typedef _CoverPaints = ({SurfacePaints surface, Paint rule, Paint circle});

/// The lid's surface, rule, circle and drawing: `0 16 26 shadow` + `0 0 40 glow` at rest,
/// `0 8 14 shadow` pressed (§4.2).
class _CoverPainter extends CustomPainter {
  _CoverPainter(this.colors, this.art, this.press)
    : _paints = _cache.putIfAbsent((colors, art), () => _build(colors, art)),
      super(repaint: Listenable.merge([press, RetroGrain.tile]));

  /// Keyed by identity: a game hands out one [CoverArt] per token set and language.
  static final _cache = <(RetroColors, CoverArt), _CoverPaints>{};

  static _CoverPaints _build(RetroColors colors, CoverArt art) => (
    surface: SurfacePaints(
      face: art.face,
      edge: art.edge,
      edgeHeight: RetroShape.edgeCover,
      resting: [
        BoxShadow(
          color: colors.shadow,
          offset: const Offset(0, 16),
          blurRadius: 26,
        ),
        BoxShadow(color: art.glow, blurRadius: 40),
      ],
      pressed: [
        BoxShadow(
          color: colors.shadow,
          offset: const Offset(0, 8),
          blurRadius: 14,
        ),
      ],
    ),
    rule: Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5
      ..color = art.line.withValues(alpha: 0.5),
    circle: Paint()..color = art.circle,
  );

  final RetroColors colors;
  final CoverArt art;
  final Animation<double> press;
  final _CoverPaints _paints;

  @override
  void paint(Canvas canvas, Size size) {
    final face = RRect.fromRectAndRadius(
      Offset.zero & size,
      const Radius.circular(RetroShape.radiusLid),
    );
    _paints.surface.paint(canvas, face, press: press.value);
    const circle = Rect.fromLTWH(145 - 98, 170 - 98, 196, 196);
    canvas
      ..save()
      ..translate(0, RetroShape.edgeCover * press.value)
      ..drawRRect(
        RRect.fromRectAndRadius(
          (Offset.zero & size).deflate(12),
          const Radius.circular(RetroShape.radiusLid - 8),
        ),
        _paints.rule,
      )
      ..drawOval(circle, _paints.circle);
    art.drawing(canvas, circle);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_CoverPainter old) =>
      !identical(old.colors, colors) ||
      !identical(old.art, art) ||
      old.press != press;
}
