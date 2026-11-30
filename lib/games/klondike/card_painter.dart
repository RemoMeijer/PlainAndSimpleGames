import 'dart:math' as math;
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:plainsimplegames_core/games/klondike/cards.dart';

import 'layout.dart' show upOffsetMin;

/// The colours the board is drawn with. Taken plainly from the Material theme until the retro
/// theme exists; a record, so two sets compare by value in `shouldRepaint`.
typedef CardColors = ({
  Color table,
  Color face,
  Color edge,
  Color black,
  Color red,
  Color back,
  Color backLine,
  Color slot,
});

CardColors cardColors(ColorScheme scheme) => (
  table: scheme.primaryContainer,
  face: scheme.surface,
  edge: scheme.outline,
  black: scheme.onSurface,
  red: scheme.error,
  back: scheme.primary,
  backLine: scheme.onPrimary.withValues(alpha: 0.6),
  slot: scheme.onPrimaryContainer.withValues(alpha: 0.35),
);

/// Top of the corner index, as a fraction of the card height.
const double _indexTop = 0.02;

/// Height of the corner index's line, as a fraction of the card height.
const double _indexHeight = 0.14;

/// The box of the corner index (rank and small suit) on a card of [size]. It lies inside the
/// top `upOffsetMin` of the card, the part a face-up card in a squeezed column always shows.
Rect indexBox(Size size) {
  assert(_indexTop + _indexHeight <= upOffsetMin);
  return Rect.fromLTWH(
    size.width * 0.07,
    size.height * _indexTop,
    size.width * 0.86,
    size.height * _indexHeight,
  );
}

/// The rank letters of the corner indices, laid out once per letter, colour and size and then
/// reused by every card and frame (ARCHITECTURE.md §9). One per board, disposed with it.
final class IndexText {
  final _laidOut = <(String, Color), TextPainter>{};
  double _height = 0;

  /// [letter] in [color], on a line exactly [height] tall.
  TextPainter of(String letter, Color color, double height) {
    if (height != _height) {
      dispose();
      _height = height;
    }
    return _laidOut[(letter, color)] ??= TextPainter(
      text: TextSpan(
        text: letter,
        style: TextStyle(
          color: color,
          fontSize: height,
          fontWeight: FontWeight.bold,
          // A line exactly one font size tall, cut evenly above and below: capitals and digits
          // stay inside it, so the index keeps to its box.
          height: 1,
          leadingDistribution: TextLeadingDistribution.even,
        ),
      ),
      textDirection: TextDirection.ltr,
      // ARCHITECTURE.md §8: card indices do not follow the system text scale; the layout
      // leaves them a fixed share of the card.
      textScaler: TextScaler.noScaling,
      maxLines: 1,
    )..layout();
  }

  void dispose() {
    for (final painter in _laidOut.values) {
      painter.dispose();
    }
    _laidOut.clear();
  }
}

/// One card, face up or face down, drawn in code (ARCHITECTURE.md R5).
class CardPainter extends CustomPainter {
  const CardPainter({
    required this.card,
    required this.faceUp,
    required this.rank,
    required this.colors,
    required this.text,
  });

  final int card;
  final bool faceUp;

  /// The rank letter of the corner index, from the ARB files.
  final String rank;
  final CardColors colors;
  final IndexText text;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final outline = _outline(size);
    _fill.color = faceUp ? colors.face : colors.back;
    canvas.drawRRect(outline, _fill);
    _stroke
      ..color = colors.edge
      ..strokeWidth = math.max(1, w * 0.01);
    canvas.drawRRect(outline.deflate(_stroke.strokeWidth / 2), _stroke);
    if (!faceUp) {
      _stroke.color = colors.backLine;
      canvas.drawRRect(outline.deflate(w * 0.08), _stroke);
      return;
    }
    final ink = isRed(card) ? colors.red : colors.black;
    final box = indexBox(size);
    final letter = text.of(rank, ink, box.height);
    letter.paint(canvas, box.topLeft);
    final pip = box.height * 0.8;
    _paintSuit(
      canvas,
      suitOf(card),
      Rect.fromLTWH(
        box.left + letter.width + w * 0.04,
        box.top + (box.height - pip) / 2,
        pip,
        pip,
      ),
      ink,
    );
    _paintSuit(
      canvas,
      suitOf(card),
      Rect.fromCenter(
        center: Offset(w / 2, size.height * 0.6),
        width: w * 0.5,
        height: w * 0.5,
      ),
      ink,
    );
  }

  @override
  bool shouldRepaint(CardPainter old) =>
      old.card != card ||
      old.faceUp != faceUp ||
      old.rank != rank ||
      old.colors != colors ||
      !identical(old.text, text);
}

/// What an empty pile shows: an outline, a faint suit on a foundation (docs/games/klondike.md
/// §10) and a ring on the stock, where a tap turns the waste back over.
class SlotPainter extends CustomPainter {
  const SlotPainter({required this.colors, this.suit, this.ring = false});

  final CardColors colors;

  /// The foundation's suit, or null for any other pile.
  final int? suit;
  final bool ring;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    _stroke
      ..color = colors.slot
      ..strokeWidth = math.max(1, w * 0.02);
    canvas.drawRRect(_outline(size).deflate(_stroke.strokeWidth / 2), _stroke);
    final centre = size.center(Offset.zero);
    if (suit case final suit?) {
      _paintSuit(
        canvas,
        suit,
        Rect.fromCenter(center: centre, width: w * 0.5, height: w * 0.5),
        colors.slot,
      );
    }
    if (ring) canvas.drawCircle(centre, w * 0.25, _stroke);
  }

  @override
  bool shouldRepaint(SlotPainter old) =>
      old.colors != colors || old.suit != suit || old.ring != ring;
}

RRect _outline(Size size) => RRect.fromRectAndRadius(
  Offset.zero & size,
  Radius.circular(size.width * 0.08),
);

// Painting is single-threaded, so one fill and one stroke serve every card (§9: reuse Paint).
final _fill = Paint();
final _stroke = Paint()..style = PaintingStyle.stroke;

/// Draws [suit] filling [rect] in [color].
void _paintSuit(Canvas canvas, int suit, Rect rect, Color color) {
  _fill.color = color;
  canvas
    ..save()
    ..translate(rect.left, rect.top)
    ..scale(rect.width, rect.height);
  for (final part in _suitParts[suit]) {
    canvas.drawPath(part, _fill);
  }
  canvas.restore();
}

/// Each suit in a 1 × 1 box, built once, by suit (♣ ♦ ♥ ♠). A suit is several shapes drawn one
/// after another rather than one path, so overlapping parts never cancel out when filled.
final List<List<Path>> _suitParts = [
  [
    Path()..addOval(_circle(0.5, 0.28, 0.22)),
    Path()..addOval(_circle(0.27, 0.57, 0.22)),
    Path()..addOval(_circle(0.73, 0.57, 0.22)),
    Path()..addOval(_circle(0.5, 0.5, 0.12)),
    _stem(),
  ],
  [
    Path()
      ..moveTo(0.5, 0)
      ..lineTo(0.88, 0.5)
      ..lineTo(0.5, 1)
      ..lineTo(0.12, 0.5)
      ..close(),
  ],
  [_heart],
  [
    // A heart upside down and a little shorter, on a stem.
    _heart.transform(
      Float64List.fromList([
        1,
        0,
        0,
        0,
        0,
        -0.8,
        0,
        0,
        0,
        0,
        1,
        0,
        0,
        0.8,
        0,
        1,
      ]),
    ),
    _stem(),
  ],
];

final Path _heart = Path()
  ..moveTo(0.5, 0.98)
  ..cubicTo(0.35, 0.8, 0, 0.6, 0, 0.32)
  ..cubicTo(0, 0.12, 0.13, 0.02, 0.27, 0.02)
  ..cubicTo(0.39, 0.02, 0.47, 0.1, 0.5, 0.2)
  ..cubicTo(0.53, 0.1, 0.61, 0.02, 0.73, 0.02)
  ..cubicTo(0.87, 0.02, 1, 0.12, 1, 0.32)
  ..cubicTo(1, 0.6, 0.65, 0.8, 0.5, 0.98)
  ..close();

Path _stem() => Path()
  ..moveTo(0.5, 0.55)
  ..quadraticBezierTo(0.52, 0.9, 0.7, 1)
  ..lineTo(0.3, 1)
  ..quadraticBezierTo(0.48, 0.9, 0.5, 0.55)
  ..close();

Rect _circle(double x, double y, double r) =>
    Rect.fromCircle(center: Offset(x, y), radius: r);
