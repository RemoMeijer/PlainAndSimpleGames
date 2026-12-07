import 'package:flutter/widgets.dart';

import 'card_drawings.dart';
import 'colors.dart';
import 'grain.dart';

/// A card back of look.md §6.3: a deep teal card with its grain, edge strip and resting shadow,
/// an inner rule and a blush target. Every measure scales with the card width (§6.1).
class CardBackPainter extends CustomPainter {
  CardBackPainter({required this.colors, this.lift = 0, this.shadow = true})
    : super(repaint: RetroGrain.tile);

  final RetroColors colors;

  /// How far the card is lifted off the table, 0–1: its shadow (look.md §4.2, §10.1).
  final double lift;

  /// Whether the card casts a shadow; a card lying on another of its pile has none (§4.2).
  final bool shadow;

  @override
  void paint(Canvas canvas, Size size) {
    final pt = cardPoint(size);
    final outline = cardOutline(size);
    cardSurface(
      colors,
      size,
      back: true,
    ).paint(canvas, outline, lift: lift, shadow: shadow);

    _stroke
      ..color = colors.backLine.withValues(alpha: 0.55)
      ..strokeWidth = 0.9 * pt;
    // Inset 3, radius `max(2, radius − 2)` = 4 at the sheet's 48 pt card, scaled like the rest.
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        outline.outerRect.deflate(3 * pt),
        Radius.circular(4 * pt),
      ),
      _stroke,
    );

    final centre = size.center(Offset.zero);
    canvas.drawCircle(centre, 14 * pt, _fill..color = colors.backMark);
    _stroke
      ..color = colors.back
      ..strokeWidth = 1.6 * pt;
    canvas
      ..drawCircle(centre, 7 * pt, _stroke)
      ..drawCircle(centre, 2 * pt, _fill..color = colors.back);
  }

  @override
  bool shouldRepaint(CardBackPainter old) =>
      old.lift != lift ||
      old.shadow != shadow ||
      !identical(old.colors, colors);
}

// Painting is single-threaded, so these serve every back (docs/ARCHITECTURE.md §9: reuse Paint).
final _fill = Paint();
final _stroke = Paint()..style = PaintingStyle.stroke;
