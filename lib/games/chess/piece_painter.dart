import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';
import 'package:plainsimplegames_core/games/chess/pieces.dart';

import 'colors.dart';
import 'piece_paths.dart';

/// Paints [piece] (`pieces.dart`) filling [square] (look.md §13.4): the ink outline (the light
/// rim for black at night), the flat fill, then the printed inner lines. No shadow: see
/// [paintPieceShadows].
void paintPiece(Canvas canvas, int piece, Rect square, ChessColors colors) {
  final shape = PieceShape.forSquare(square.width)[piece & 7]!;
  final isBlack = piece & black != 0;
  canvas
    ..save()
    ..translate(square.left, square.top)
    ..drawPath(
      shape.body,
      _outline
        ..color = isBlack ? colors.blackOutline : colors.whiteOutline
        ..strokeWidth = PieceShape.outline(square.width),
    )
    ..drawPath(
      shape.body,
      _fill..color = isBlack ? colors.blackFill : colors.whiteFill,
    );
  final lines = isBlack ? colors.blackLines : colors.whiteLines;
  canvas.drawPath(
    shape.lines,
    _line
      ..color = lines
      ..strokeWidth = PieceShape.line(square.width),
  );
  if (shape.dots case final dots?) canvas.drawPath(dots, _fill..color = lines);
  canvas.restore();
}

/// A soft lamp shadow in CSS terms (look.md §4.2) at a 42 pt square: [offset], [blur] and
/// [color].
typedef PieceShadow = ({Offset offset, double blur, Color color});

/// A piece standing on the board: `0.5 1.3 1.8 shadow` at a 42 pt square.
PieceShadow restingShadow(ChessColors colors) =>
    (offset: const Offset(.5, 1.3), blur: 1.8, color: colors.shadow);

/// A piece picked up: `1.5 5 6`, in the lifted shadow's colour.
PieceShadow liftedShadow(ChessColors colors) =>
    (offset: const Offset(1.5, 5), blur: 6, color: colors.liftedShadow);

/// The shadow [t] of the way from [a] to [b].
PieceShadow lerpShadow(PieceShadow a, PieceShadow b, double t) => (
  offset: Offset.lerp(a.offset, b.offset, t)!,
  blur: ui.lerpDouble(a.blur, b.blur, t)!,
  color: Color.lerp(a.color, b.color, t)!,
);

/// Paints the soft shadow of every piece in [pieces] (a piece and the square it fills), scaled
/// by [scale] from the 42 pt square [shadow] is given at.
///
/// The silhouettes (fill and outline) are drawn solid into one layer that is tinted and blurred
/// as a whole: drawing each part with its own blurred paint would darken where the outline
/// overlaps the fill. A CSS blur is twice the Gaussian's sigma, as in the drawings' SVG filter.
void paintPieceShadows(
  Canvas canvas,
  Iterable<(int, Rect)> pieces,
  PieceShadow shadow,
  double scale,
) {
  if (pieces.isEmpty) return;
  final offset = shadow.offset * scale;
  final sigma = shadow.blur / 2 * scale;
  var bounds = Rect.zero;
  for (final (_, square) in pieces) {
    bounds = bounds.isEmpty ? square : bounds.expandToInclude(square);
  }
  canvas.saveLayer(
    bounds.shift(offset).inflate(3 * sigma + 1),
    Paint()
      ..colorFilter = ColorFilter.mode(shadow.color, BlendMode.srcIn)
      ..imageFilter = sigma > 0
          ? ui.ImageFilter.blur(sigmaX: sigma, sigmaY: sigma)
          : null,
  );
  for (final (piece, square) in pieces) {
    final shape = PieceShape.forSquare(square.width)[piece & 7]!;
    canvas
      ..save()
      ..translate(square.left + offset.dx, square.top + offset.dy)
      ..drawPath(
        shape.body,
        _solidOutline..strokeWidth = PieceShape.outline(square.width),
      )
      ..drawPath(shape.body, _solid)
      ..restore();
  }
  canvas.restore();
}

/// One piece as a widget, filling its box, without a shadow: the promotion card's choices and
/// (later) the captured pieces beside the board.
class ChessPieceView extends StatelessWidget {
  const ChessPieceView({required this.piece, required this.size, super.key});

  /// A piece as `pieces.dart` numbers it.
  final int piece;
  final double size;

  @override
  Widget build(BuildContext context) => CustomPaint(
    size: Size.square(size),
    painter: _PiecePainter(piece, ChessColors.of(context)),
  );
}

class _PiecePainter extends CustomPainter {
  _PiecePainter(this.piece, this.colors);

  final int piece;
  final ChessColors colors;

  @override
  void paint(Canvas canvas, Size size) =>
      paintPiece(canvas, piece, Offset.zero & size, colors);

  @override
  bool shouldRepaint(_PiecePainter old) =>
      old.piece != piece || !identical(old.colors, colors);
}

// Painting is single-threaded, so these serve every piece (docs/ARCHITECTURE.md §9: reuse Paint).
final _fill = Paint();
final _outline = Paint()
  ..style = PaintingStyle.stroke
  ..strokeJoin = StrokeJoin.round;
final _line = Paint()
  ..style = PaintingStyle.stroke
  ..strokeCap = StrokeCap.round
  ..strokeJoin = StrokeJoin.round;
final _solid = Paint();
final _solidOutline = Paint()
  ..style = PaintingStyle.stroke
  ..strokeJoin = StrokeJoin.round;
