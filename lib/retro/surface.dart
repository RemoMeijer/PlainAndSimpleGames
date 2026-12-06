import 'package:flutter/widgets.dart';

import 'grain.dart';

/// The paints of one kind of object lying on the table (docs/look.md §4.1, §4.2): its soft
/// shadows, its edge strip and its face. Build it once per colour set and reuse it.
///
/// The edge strip is drawn, not a `BoxShadow`, so it stays crisp and a press can shrink it; the
/// shadows are blurred rounded rectangles in the shadow token, not `Canvas.drawShadow`, whose
/// Material light doesn't match the one lamp (§15.2).
class SurfacePaints {
  SurfacePaints({
    required Color face,
    required Color edge,
    required this.edgeHeight,
    required this.resting,
    this.pressed = const [],
    this.lifted = const [],
  }) : _face = Paint()..color = face,
       _edge = Paint()..color = edge,
       _restingPaints = [for (final s in resting) s.toPaint()],
       _pressedPaints = [for (final s in pressed) s.toPaint()],
       _liftedPaints = [for (final s in lifted) s.toPaint()];

  final double edgeHeight;

  /// The shadows at rest and fully pressed, in CSS terms (offset, blur, colour).
  final List<BoxShadow> resting;
  final List<BoxShadow> pressed;

  /// The shadows of a card lifted off the table while it moves (§4.2, §10.1).
  final List<BoxShadow> lifted;

  final Paint _face;
  final Paint _edge;
  final List<Paint> _restingPaints;
  final List<Paint> _pressedPaints;
  final List<Paint> _liftedPaints;

  /// Paints the object whose face rests at [face]. [press] runs from 0 (resting) to 1 (pushed
  /// down onto its edge): the face moves down by up to [edgeHeight] while the edge strip, whose
  /// bottom stays put, shrinks to nothing and the shadow tightens (§10.6). [lift] runs from 0
  /// (resting) to 1 (lifted): the shadow turns into the lifted one; the face stays put.
  /// Without a [shadow] none is drawn.
  void paint(
    Canvas canvas,
    RRect face, {
    double press = 0,
    double lift = 0,
    bool shadow = true,
  }) {
    final top = face.shift(Offset(0, edgeHeight * press));
    if (shadow && lift > 0) {
      _paintShadows(canvas, top, lift, lifted, _liftedPaints);
    } else if (shadow) {
      _paintShadows(canvas, top, press, pressed, _pressedPaints);
    }
    if (press < 1) canvas.drawRRect(face.shift(Offset(0, edgeHeight)), _edge);
    canvas.drawRRect(top, _face);
    RetroGrain.paintOver(canvas, top);
  }

  /// The shadows [t] of the way from resting to [to], whose cached paints are [toPaints].
  void _paintShadows(
    Canvas canvas,
    RRect face,
    double t,
    List<BoxShadow> to,
    List<Paint> toPaints,
  ) {
    if (t <= 0 || t >= 1) {
      final (shadows, paints) = t <= 0
          ? (resting, _restingPaints)
          : (to, toPaints);
      for (final (i, shadow) in shadows.indexed) {
        _drawShadow(canvas, face, shadow, paints[i]);
      }
      return;
    }
    // Only while a press or a move animates: a new paint per frame is fine for those frames.
    for (final shadow in BoxShadow.lerpList(resting, to, t)!) {
      _drawShadow(canvas, face, shadow, shadow.toPaint());
    }
  }

  static void _drawShadow(
    Canvas canvas,
    RRect face,
    BoxShadow shadow,
    Paint paint,
  ) {
    canvas.drawRRect(
      face.shift(shadow.offset).inflate(shadow.spreadRadius),
      paint,
    );
  }
}
