import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import 'card_drawings.dart';
import 'colors.dart';
import 'grain.dart';
import 'type.dart';

/// The faint mark in an empty place (docs/look.md §8.2). Sizes are given at a 48 pt wide slot
/// and scale with it.
@immutable
class SlotMark {
  /// A recycle arrow, 22 pt (the stock).
  static const recycle = SlotMark._(_MarkKind.recycle);

  /// A small ring, r 5.5 (the waste).
  static const ring = SlotMark._(_MarkKind.ring);

  const SlotMark._(this._kind) : shape = null, letter = null;

  /// A filled shape in a 100 × 100 box drawn 20 pt wide, e.g. a foundation's suit. Pass a
  /// cached path: marks compare it by identity.
  const SlotMark.shape(Path this.shape)
    : _kind = _MarkKind.shape,
      letter = null;

  /// A letter, 15 pt, weight 700, e.g. the K of an empty column (from the ARB files).
  const SlotMark.letter(String this.letter)
    : _kind = _MarkKind.letter,
      shape = null;

  final _MarkKind _kind;
  final Path? shape;
  final String? letter;

  @override
  bool operator ==(Object other) =>
      other is SlotMark &&
      other._kind == _kind &&
      identical(other.shape, shape) &&
      other.letter == letter;

  @override
  int get hashCode => Object.hash(_kind, shape, letter);
}

enum _MarkKind { recycle, ring, shape, letter }

/// An empty place: a card-sized hollow pressed into the table (docs/look.md §4.2, §8.2, §15.2).
/// Fill `slot` with grain, an inner shadow at the top, a 1 pt light rim along the bottom inside
/// edge, and its faint mark in `slot-mark`. No edge strip, no outer shadow.
class SlotPainter extends CustomPainter {
  SlotPainter({required this.colors, required this.mark})
    : _fill = Paint()..color = colors.slot,
      _markFill = Paint()..color = colors.slotMark,
      _markStroke = Paint()
        ..color = colors.slotMark
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
      super(repaint: RetroGrain.tile);

  final RetroColors colors;
  final SlotMark mark;

  final Paint _fill;
  final Paint _markFill;
  final Paint _markStroke;

  /// Paints a hollow pressed into the table at [slot], filled with [fill] and grain (§4.2): the
  /// inner shadow at the top and the light rim along the bottom. Also the hollow of a switch
  /// (§8.6).
  static void paintHollow(Canvas canvas, RRect slot, Paint fill) {
    canvas
      ..drawRRect(slot, fill)
      ..save()
      ..clipRRect(slot);
    RetroGrain.paintOver(canvas, slot);
    // A frame around the hollow, shifted down and blurred, shows only along its top inside.
    canvas
      ..drawPath(_frame(slot, _innerShadow.offset), _innerShadowPaint)
      ..drawPath(_frame(slot, const Offset(0, -1)), _rimPaint)
      ..restore();
  }

  /// Laid-out letters by letter and colour, for one slot scale at a time: the board has one
  /// card size, so this stays at a few entries (docs/ARCHITECTURE.md §9, Painting).
  static final _letters = <(String, Color), TextPainter>{};
  static double? _lettersScale;

  // The sheet's inset shadows: `inset 0 1.5 2 rgba(0,0,0,.10)` and `inset 0 -1 0
  // rgba(255,255,255,.18)`, the same in light and night (§4.2).
  static const _innerShadow = BoxShadow(
    color: Color.fromRGBO(0, 0, 0, .10),
    offset: Offset(0, 1.5),
    blurRadius: 2,
  );
  static final _innerShadowPaint = _innerShadow.toPaint();
  static final _rimPaint = Paint()
    ..color = const Color.fromRGBO(255, 255, 255, .18);

  @override
  void paint(Canvas canvas, Size size) {
    paintHollow(canvas, cardOutline(size), _fill);
    _paintMark(canvas, size);
  }

  static Path _frame(RRect slot, Offset shift) => Path()
    ..fillType = PathFillType.evenOdd
    ..addRect(slot.outerRect.inflate(8))
    ..addRRect(slot.shift(shift));

  void _paintMark(Canvas canvas, Size size) {
    final scale = cardPoint(size);
    final centre = size.center(Offset.zero);
    _markStroke.strokeWidth = 2 * scale;
    switch (mark._kind) {
      case _MarkKind.ring:
        canvas.drawCircle(centre, 5.5 * scale, _markStroke);
      case _MarkKind.recycle:
        canvas.drawPath(_recycle(centre, scale), _markStroke);
      case _MarkKind.shape:
        final side = 20 * scale;
        canvas
          ..save()
          ..translate(centre.dx - side / 2, centre.dy - side / 2)
          ..scale(side / 100)
          ..drawPath(mark.shape!, _markFill)
          ..restore();
      case _MarkKind.letter:
        final letter = _letterFor(scale);
        letter.paint(
          canvas,
          centre - Offset(letter.width / 2, letter.height / 2),
        );
    }
  }

  /// An open circle with an arrow head at its end, 22 pt across with the head.
  static Path _recycle(Offset centre, double scale) {
    final radius = 8 * scale;
    const start = -math.pi / 2 + 0.6;
    const sweep = 2 * math.pi - 1.2;
    const end = start + sweep;
    final tip = centre + Offset(math.cos(end), math.sin(end)) * radius;
    // Clockwise, so the arrow points along the tangent (−sin, cos) at its end.
    const heading = end + math.pi / 2;
    final wing = 4.5 * scale;
    Offset back(double turn) =>
        tip - Offset(math.cos(heading + turn), math.sin(heading + turn)) * wing;
    return Path()
      ..addArc(Rect.fromCircle(center: centre, radius: radius), start, sweep)
      ..moveTo(back(math.pi / 4).dx, back(math.pi / 4).dy)
      ..lineTo(tip.dx, tip.dy)
      ..lineTo(back(-math.pi / 4).dx, back(-math.pi / 4).dy);
  }

  TextPainter _letterFor(double scale) {
    if (_lettersScale != scale) {
      for (final letter in _letters.values) {
        letter.dispose();
      }
      _letters.clear();
      _lettersScale = scale;
    }
    // Sized from the slot like a card index, not by the system text scale.
    return _letters.putIfAbsent(
      (mark.letter!, colors.slotMark),
      () => TextPainter(
        text: TextSpan(
          text: mark.letter,
          style: TextStyle(
            fontFamily: RetroType.fontFamily,
            fontSize: 15 * scale,
            fontWeight: FontWeight.w700,
            color: colors.slotMark,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout(),
    );
  }

  @override
  bool shouldRepaint(SlotPainter old) =>
      !identical(old.colors, colors) || old.mark != mark;
}
