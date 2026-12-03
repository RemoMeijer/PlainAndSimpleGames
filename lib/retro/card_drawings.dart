import 'package:flutter/widgets.dart';

import 'colors.dart';
import 'shape.dart';
import 'surface.dart';

/// The suits and court drawings of docs/look.md §6.4, our own artwork, drawn in code: the
/// bundled Nunito subset has no suit glyphs. Every path lives in the sheet's 100 × 100 box and is
/// built once (docs/ARCHITECTURE.md §9, Painting).
///
/// Suits are indexed 0 clubs, 1 diamonds, 2 hearts, 3 spades: the order of the card numbering
/// and of the Solitaire foundations (docs/games/klondike.md §3).
final List<Path> suitPaths = [
  // Three circles of r 19 and a flared stem. All parts wind clockwise, so their overlaps stay
  // filled under the non-zero rule.
  Path()
    ..addOval(Rect.fromCircle(center: const Offset(50, 27), radius: 19))
    ..addOval(Rect.fromCircle(center: const Offset(28, 57), radius: 19))
    ..addOval(Rect.fromCircle(center: const Offset(72, 57), radius: 19))
    ..moveTo(46, 52)
    ..lineTo(54, 52)
    ..cubicTo(54, 72, 58, 84, 66, 94)
    ..lineTo(34, 94)
    ..cubicTo(42, 84, 46, 72, 46, 52)
    ..close(),
  Path()
    ..moveTo(50, 5)
    ..cubicTo(60, 22, 74, 38, 90, 50)
    ..cubicTo(74, 62, 60, 78, 50, 95)
    ..cubicTo(40, 78, 26, 62, 10, 50)
    ..cubicTo(26, 38, 40, 22, 50, 5)
    ..close(),
  Path()
    ..moveTo(50, 90)
    ..cubicTo(22, 70, 6, 54, 6, 34)
    ..cubicTo(6, 19, 17, 9, 30, 9)
    ..cubicTo(40, 9, 46, 15, 50, 23)
    ..cubicTo(54, 15, 60, 9, 70, 9)
    ..cubicTo(83, 9, 94, 19, 94, 34)
    ..cubicTo(94, 54, 78, 70, 50, 90)
    ..close(),
  Path()
    ..moveTo(50, 6)
    ..cubicTo(60, 24, 90, 38, 90, 60)
    ..cubicTo(90, 74, 80, 82, 69, 82)
    ..cubicTo(61, 82, 56, 78, 53, 72)
    ..cubicTo(54, 82, 58, 89, 66, 94)
    ..lineTo(34, 94)
    ..cubicTo(42, 89, 46, 82, 47, 72)
    ..cubicTo(44, 78, 39, 82, 31, 82)
    ..cubicTo(20, 82, 10, 74, 10, 60)
    ..cubicTo(10, 38, 40, 24, 50, 6)
    ..close(),
];

/// The court drawings, stroked: jack (quill), queen (flower), king (crown), in rank order.
final List<Path> courtPaths = [
  Path()
    ..moveTo(26, 78)
    ..cubicTo(28, 50, 46, 30, 78, 22)
    ..cubicTo(74, 52, 56, 70, 26, 78)
    ..close()
    ..moveTo(26, 78)
    ..lineTo(60, 40),
  Path()
    ..addOval(Rect.fromCircle(center: const Offset(50, 50), radius: 9))
    ..moveTo(50, 41)
    ..cubicTo(38, 20, 62, 20, 50, 41)
    ..moveTo(59, 50)
    ..cubicTo(80, 38, 80, 62, 59, 50)
    ..moveTo(50, 59)
    ..cubicTo(62, 80, 38, 80, 50, 59)
    ..moveTo(41, 50)
    ..cubicTo(20, 62, 20, 38, 41, 50),
  Path()
    ..moveTo(24, 66)
    ..lineTo(19, 33)
    ..lineTo(37, 47)
    ..lineTo(50, 24)
    ..lineTo(63, 47)
    ..lineTo(81, 33)
    ..lineTo(76, 66)
    ..close()
    ..moveTo(26, 78)
    ..lineTo(74, 78),
];

// Painting is single-threaded, so one fill and one stroke serve every drawing (§9: reuse Paint).
final _fill = Paint();
final _stroke = Paint()
  ..style = PaintingStyle.stroke
  // 7 in the 100-unit box; the canvas scale takes it to the drawing's size.
  ..strokeWidth = 7
  ..strokeCap = StrokeCap.round
  ..strokeJoin = StrokeJoin.round;

/// Fills [suit] (0 clubs, 1 diamonds, 2 hearts, 3 spades) into the square [box] in [color].
void paintSuit(Canvas canvas, int suit, Rect box, Color color) =>
    _paint(canvas, suitPaths[suit], box, _fill..color = color);

/// Strokes the drawing of court [rank] (10 jack, 11 queen, 12 king) into the square [box].
void paintCourt(Canvas canvas, int rank, Rect box, Color color) =>
    _paint(canvas, courtPaths[rank - 10], box, _stroke..color = color);

/// The rounded outline of a card-shaped thing of [size] (cards, slots), radius `radiusCard`
/// (look.md §2.1).
RRect cardOutline(Size size) => RRect.fromRectAndRadius(
  Offset.zero & size,
  Radius.circular(size.width * RetroShape.radiusCardOfWidth),
);

/// One look-sheet point on a card-shaped thing [size] wide: the sheet gives every card measure
/// at a 48 pt card, and they all scale with its width (§6.1).
double cardPoint(Size size) => size.width / 48;

/// The paper, edge strip, shadows and grain of a card (look.md §4.1–§4.3, §6.2, §6.3):
/// [back] for a card back, else a face.
SurfacePaints cardSurface(RetroColors colors, Size size, {required bool back}) {
  // Every screen paints one card size at a time, so only that size is kept: a resize drops
  // the old paints instead of collecting a set per size.
  if (size.width != _surfacesWidth) {
    _surfaces.clear();
    _surfacesWidth = size.width;
  }
  return _surfaces[(colors, back)] ??= SurfacePaints(
    face: back ? colors.back : colors.paper,
    edge: back ? colors.backEdge : colors.paperEdge,
    edgeHeight: RetroShape.edgeCard * cardPoint(size),
    // `1 3 5 shadow` at rest; lifted `3 13 18` light, `2 14 18` night (§4.2).
    resting: [
      BoxShadow(
        color: colors.shadow,
        offset: const Offset(1, 3),
        blurRadius: 5,
      ),
    ],
    lifted: [
      colors.brightness == Brightness.dark
          ? const BoxShadow(
              color: Color.fromRGBO(0, 0, 0, .5),
              offset: Offset(2, 14),
              blurRadius: 18,
            )
          : const BoxShadow(
              color: Color.fromRGBO(60, 40, 30, .24),
              offset: Offset(3, 13),
              blurRadius: 18,
            ),
    ],
  );
}

final _surfaces = <(RetroColors, bool), SurfacePaints>{};
double _surfacesWidth = 0;

void _paint(Canvas canvas, Path path, Rect box, Paint paint) {
  canvas
    ..save()
    ..translate(box.left, box.top)
    ..scale(box.width / 100)
    ..drawPath(path, paint)
    ..restore();
}
