import 'package:flutter/widgets.dart';

import 'colors.dart';
import 'shape.dart';
import 'surface.dart';

/// A printed card with [radius]: paper with grain, a 5 pt `paper-edge` strip and the win shadow
/// (§4). The win card, and the settings menu (§8.6).
class PrintedCardPainter extends CustomPainter {
  PrintedCardPainter(this.colors, {required this.radius})
    : _surface = _surfaces[colors] ??= SurfacePaints(
        face: colors.paper,
        edge: colors.paperEdge,
        edgeHeight: RetroShape.edgeWinCard,
        resting: const [
          BoxShadow(
            color: Color.fromRGBO(0, 0, 0, .22),
            offset: Offset(0, 18),
            blurRadius: 30,
          ),
        ],
      );

  static final _surfaces = <RetroColors, SurfacePaints>{};

  final RetroColors colors;
  final double radius;
  final SurfacePaints _surface;

  @override
  void paint(Canvas canvas, Size size) => _surface.paint(
    canvas,
    RRect.fromRectAndRadius(Offset.zero & size, Radius.circular(radius)),
  );

  @override
  bool shouldRepaint(PrintedCardPainter old) =>
      !identical(old.colors, colors) || old.radius != radius;
}
