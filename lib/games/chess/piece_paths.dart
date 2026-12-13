import 'dart:typed_data';
import 'dart:ui';

import 'package:plainsimplegames_core/games/chess/pieces.dart';

/// One piece of the drawn set "line detail" (docs/look.md §13.4), its paths laid out for one
/// square size: the shape, outlined and filled; the printed inner lines; and the knight's eye
/// and nostril, filled in the lines' colour.
final class PieceShape {
  const PieceShape._(this.body, this.lines, this.dots);

  /// Stroked [outline] wide with round joins in the outline colour, then filled: half the stroke
  /// shows outside the fill as the outline.
  final Path body;

  /// Stroked [line] wide with round ends and joins.
  final Path lines;

  /// Filled in the lines' colour; null for every piece but the knight.
  final Path? dots;

  /// The drawings' box: 102 units from (−1, −2.5), the drawn 100-unit box with room for the
  /// outline, mapped onto the whole square.
  static const _boxLeft = -1.0;
  static const _boxTop = -2.5;
  static const _boxSide = 102.0;

  /// The outline's and the inner lines' widths, in the drawings' units (look.md §13.4).
  static const _outline = 6.0;
  static const _line = 2.6;

  /// The six shapes in the drawings' units, by piece type (`pieces.dart`), made once.
  static final Map<int, PieceShape> _drawn = {
    pawn: PieceShape._(_pawnBody(), _pawnLines(), null),
    knight: PieceShape._(_knightBody(), _knightLines(), _knightDots()),
    bishop: PieceShape._(_bishopBody(), _bishopLines(), null),
    rook: PieceShape._(_rookBody(), _rookLines(), null),
    queen: PieceShape._(_queenBody(), _queenLines(), null),
    king: PieceShape._(_kingBody(), _kingLines(), null),
  };

  /// The shapes laid out for squares [side] points wide, top left at the origin, by piece type.
  /// Kept per size (docs/ARCHITECTURE.md §9): the board, the promotion card and the side rows
  /// each draw at one size, so only a few sizes are ever kept.
  static Map<int, PieceShape> forSquare(double side) {
    if (_sized[side] case final shapes?) return shapes;
    if (_sized.length >= 6) _sized.clear();
    final scale = side / _boxSide;
    final matrix = Float64List(16)
      ..[0] = scale
      ..[5] = scale
      ..[10] = 1
      ..[12] = -_boxLeft * scale
      ..[13] = -_boxTop * scale
      ..[15] = 1;
    return _sized[side] = {
      for (final MapEntry(key: type, value: shape) in _drawn.entries)
        type: PieceShape._(
          shape.body.transform(matrix),
          shape.lines.transform(matrix),
          shape.dots?.transform(matrix),
        ),
    };
  }

  static final _sized = <double, Map<int, PieceShape>>{};

  /// The outline's width on a square [side] points wide.
  static double outline(double side) => _outline * side / _boxSide;

  /// The inner lines' width on a square [side] points wide.
  static double line(double side) => _line * side / _boxSide;
}

extension on Path {
  /// SVG's `A r ry 0 1 0 x y`, the only arc the drawings use: half a circle or ellipse,
  /// counter-clockwise. Kept as drawn, since the direction decides how overlapping parts fill.
  void halfArc(double x, double y, double r, [double? ry]) => arcToPoint(
    Offset(x, y),
    radius: Radius.elliptical(r, ry ?? r),
    largeArc: true,
    clockwise: false,
  );
}

// The paths below are the drawn SVG paths of the set, converted command for command (M, L, Q,
// C, A, Z), in the drawings' units.

Path _pawnBody() => Path()
  ..moveTo(39, 31)
  ..halfArc(61, 31, 11)
  ..halfArc(39, 31, 11)
  ..close()
  ..moveTo(50, 42.5)
  ..lineTo(59, 42.5)
  ..quadraticBezierTo(61.5, 42.5, 61.5, 45)
  ..lineTo(61.5, 46)
  ..quadraticBezierTo(61.5, 48.5, 59, 48.5)
  ..lineTo(56, 48.5)
  ..lineTo(56.5, 54.25)
  ..quadraticBezierTo(57, 60, 59.44, 65.23)
  ..lineTo(64, 75)
  ..lineTo(67, 75)
  ..quadraticBezierTo(68.5, 75, 68.5, 76.5)
  ..lineTo(68.5, 80)
  ..lineTo(71, 80)
  ..quadraticBezierTo(72.5, 80, 72.5, 81.5)
  ..lineTo(72.5, 87.5)
  ..quadraticBezierTo(72.5, 90, 70, 90)
  ..lineTo(50, 90)
  ..lineTo(30, 90)
  ..quadraticBezierTo(27.5, 90, 27.5, 87.5)
  ..lineTo(27.5, 81.5)
  ..quadraticBezierTo(27.5, 80, 29, 80)
  ..lineTo(31.5, 80)
  ..lineTo(31.5, 76.5)
  ..quadraticBezierTo(31.5, 75, 33, 75)
  ..lineTo(36, 75)
  ..lineTo(40.56, 65.23)
  ..quadraticBezierTo(43, 60, 43.5, 54.25)
  ..lineTo(44, 48.5)
  ..lineTo(41, 48.5)
  ..quadraticBezierTo(38.5, 48.5, 38.5, 46)
  ..lineTo(38.5, 45)
  ..quadraticBezierTo(38.5, 42.5, 41, 42.5)
  ..lineTo(50, 42.5)
  ..close();

Path _pawnLines() => Path()
  ..moveTo(44, 48.5)
  ..lineTo(56, 48.5)
  ..moveTo(31.5, 80)
  ..lineTo(68.5, 80);

Path _rookBody() => Path()
  ..moveTo(50, 20)
  ..lineTo(54.5, 20)
  ..quadraticBezierTo(55.5, 20, 55.5, 21)
  ..lineTo(55.5, 26)
  ..quadraticBezierTo(55.5, 27, 56.5, 27)
  ..lineTo(60, 27)
  ..quadraticBezierTo(61, 27, 61, 26)
  ..lineTo(61, 21)
  ..quadraticBezierTo(61, 20, 62, 20)
  ..lineTo(71, 20)
  ..quadraticBezierTo(72.5, 20, 72.5, 21.5)
  ..lineTo(72.5, 31.5)
  ..quadraticBezierTo(72.5, 33, 71.25, 33.83)
  ..lineTo(66.5, 37)
  ..lineTo(66.94, 65.39)
  ..quadraticBezierTo(67, 69, 69, 72)
  ..lineTo(71, 75)
  ..lineTo(71, 80)
  ..lineTo(73.5, 80)
  ..quadraticBezierTo(75, 80, 75, 81.5)
  ..lineTo(75, 87.5)
  ..quadraticBezierTo(75, 90, 72.5, 90)
  ..lineTo(50, 90)
  ..lineTo(27.5, 90)
  ..quadraticBezierTo(25, 90, 25, 87.5)
  ..lineTo(25, 81.5)
  ..quadraticBezierTo(25, 80, 26.5, 80)
  ..lineTo(29, 80)
  ..lineTo(29, 75)
  ..lineTo(31, 72)
  ..quadraticBezierTo(33, 69, 33.06, 65.39)
  ..lineTo(33.5, 37)
  ..lineTo(28.75, 33.83)
  ..quadraticBezierTo(27.5, 33, 27.5, 31.5)
  ..lineTo(27.5, 21.5)
  ..quadraticBezierTo(27.5, 20, 29, 20)
  ..lineTo(38, 20)
  ..quadraticBezierTo(39, 20, 39, 21)
  ..lineTo(39, 26)
  ..quadraticBezierTo(39, 27, 40, 27)
  ..lineTo(43.5, 27)
  ..quadraticBezierTo(44.5, 27, 44.5, 26)
  ..lineTo(44.5, 21)
  ..quadraticBezierTo(44.5, 20, 45.5, 20)
  ..lineTo(50, 20)
  ..close();

Path _rookLines() => Path()
  ..moveTo(33.5, 37)
  ..lineTo(66.5, 37)
  ..moveTo(29, 80)
  ..lineTo(71, 80);

Path _bishopBody() => Path()
  ..moveTo(45, 15)
  ..halfArc(55, 15, 5)
  ..halfArc(45, 15, 5)
  ..close()
  ..moveTo(50, 20.5)
  ..lineTo(53.33, 23.06)
  ..quadraticBezierTo(56.5, 25.5, 58.72, 28.83)
  ..lineTo(60.28, 31.17)
  ..quadraticBezierTo(62.5, 34.5, 62.75, 38.5)
  ..lineTo(62.75, 38.5)
  ..quadraticBezierTo(63, 42.5, 61.01, 45.98)
  ..lineTo(59, 49.5)
  ..lineTo(60.75, 50)
  ..quadraticBezierTo(62.5, 50.5, 62.5, 52.32)
  ..lineTo(62.5, 54)
  ..quadraticBezierTo(62.5, 56, 60.5, 56)
  ..lineTo(57, 56)
  ..lineTo(57.25, 60.5)
  ..quadraticBezierTo(57.5, 65, 59.92, 68.8)
  ..lineTo(64.5, 76)
  ..lineTo(67.5, 76)
  ..quadraticBezierTo(69, 76, 69, 77.5)
  ..lineTo(69, 81)
  ..lineTo(71.5, 81)
  ..quadraticBezierTo(73, 81, 73, 82.5)
  ..lineTo(73, 87.5)
  ..quadraticBezierTo(73, 90, 70.5, 90)
  ..lineTo(50, 90)
  ..lineTo(29.5, 90)
  ..quadraticBezierTo(27, 90, 27, 87.5)
  ..lineTo(27, 82.5)
  ..quadraticBezierTo(27, 81, 28.5, 81)
  ..lineTo(31, 81)
  ..lineTo(31, 77.5)
  ..quadraticBezierTo(31, 76, 32.5, 76)
  ..lineTo(35.5, 76)
  ..lineTo(40.08, 68.8)
  ..quadraticBezierTo(42.5, 65, 42.75, 60.5)
  ..lineTo(43, 56)
  ..lineTo(39.5, 56)
  ..quadraticBezierTo(37.5, 56, 37.5, 54)
  ..lineTo(37.5, 52.32)
  ..quadraticBezierTo(37.5, 50.5, 39.25, 50)
  ..lineTo(41, 49.5)
  ..lineTo(38.99, 45.98)
  ..quadraticBezierTo(37, 42.5, 37.25, 38.5)
  ..lineTo(37.25, 38.5)
  ..quadraticBezierTo(37.5, 34.5, 39.72, 31.17)
  ..lineTo(41.28, 28.83)
  ..quadraticBezierTo(43.5, 25.5, 46.67, 23.06)
  ..lineTo(50, 20.5)
  ..close();

Path _bishopLines() => Path()
  ..moveTo(60.5, 29.5)
  ..lineTo(50.5, 39.5)
  ..moveTo(41.3, 49.7)
  ..lineTo(58.7, 49.7)
  ..moveTo(43, 56)
  ..lineTo(57, 56)
  ..moveTo(31, 81)
  ..lineTo(69, 81);

Path _queenBody() => Path()
  ..moveTo(46.1, 16.5)
  ..halfArc(53.9, 16.5, 3.9)
  ..halfArc(46.1, 16.5, 3.9)
  ..close()
  ..moveTo(60.6, 21)
  ..halfArc(67.8, 21, 3.6)
  ..halfArc(60.6, 21, 3.6)
  ..close()
  ..moveTo(32.2, 21)
  ..halfArc(39.4, 21, 3.6)
  ..halfArc(32.2, 21, 3.6)
  ..close()
  ..moveTo(74.6, 27)
  ..halfArc(81.4, 27, 3.4)
  ..halfArc(74.6, 27, 3.4)
  ..close()
  ..moveTo(18.6, 27)
  ..halfArc(25.4, 27, 3.4)
  ..halfArc(18.6, 27, 3.4)
  ..close()
  ..moveTo(50, 22)
  ..lineTo(54.71, 34.25)
  ..quadraticBezierTo(55, 35, 55.52, 34.39)
  ..lineTo(63.5, 25)
  ..lineTo(67.25, 36.24)
  ..quadraticBezierTo(67.5, 37, 68.13, 36.51)
  ..lineTo(76.5, 30)
  ..lineTo(67.1, 44.33)
  ..quadraticBezierTo(66, 46, 64.09, 46.59)
  ..lineTo(59.5, 48)
  ..lineTo(61.25, 48.75)
  ..quadraticBezierTo(63, 49.5, 63, 51.4)
  ..lineTo(63, 52.5)
  ..quadraticBezierTo(63, 54.5, 61, 54.5)
  ..lineTo(57.5, 54.5)
  ..lineTo(58, 59.75)
  ..quadraticBezierTo(58.5, 65, 61.33, 69.45)
  ..lineTo(65.5, 76)
  ..lineTo(68.5, 76)
  ..quadraticBezierTo(70, 76, 70, 77.5)
  ..lineTo(70, 81)
  ..lineTo(73.5, 81)
  ..quadraticBezierTo(75, 81, 75, 82.5)
  ..lineTo(75, 87.5)
  ..quadraticBezierTo(75, 90, 72.5, 90)
  ..lineTo(50, 90)
  ..lineTo(27.5, 90)
  ..quadraticBezierTo(25, 90, 25, 87.5)
  ..lineTo(25, 82.5)
  ..quadraticBezierTo(25, 81, 26.5, 81)
  ..lineTo(30, 81)
  ..lineTo(30, 77.5)
  ..quadraticBezierTo(30, 76, 31.5, 76)
  ..lineTo(34.5, 76)
  ..lineTo(38.67, 69.45)
  ..quadraticBezierTo(41.5, 65, 42, 59.75)
  ..lineTo(42.5, 54.5)
  ..lineTo(39, 54.5)
  ..quadraticBezierTo(37, 54.5, 37, 52.5)
  ..lineTo(37, 51.4)
  ..quadraticBezierTo(37, 49.5, 38.75, 48.75)
  ..lineTo(40.5, 48)
  ..lineTo(35.91, 46.59)
  ..quadraticBezierTo(34, 46, 32.9, 44.33)
  ..lineTo(23.5, 30)
  ..lineTo(31.87, 36.51)
  ..quadraticBezierTo(32.5, 37, 32.75, 36.24)
  ..lineTo(36.5, 25)
  ..lineTo(44.48, 34.39)
  ..quadraticBezierTo(45, 35, 45.29, 34.25)
  ..lineTo(50, 22)
  ..close();

Path _queenLines() => Path()
  ..moveTo(30.8, 41.5)
  ..lineTo(69.2, 41.5)
  ..moveTo(42.5, 54.5)
  ..lineTo(57.5, 54.5)
  ..moveTo(30, 81)
  ..lineTo(70, 81);

Path _kingBody() => Path()
  ..moveTo(48, 5.5)
  ..lineTo(52, 5.5)
  ..quadraticBezierTo(53, 5.5, 53, 6.5)
  ..lineTo(53, 9.6)
  ..lineTo(56.25, 9.6)
  ..quadraticBezierTo(57.25, 9.6, 57.25, 10.6)
  ..lineTo(57.25, 14.2)
  ..quadraticBezierTo(57.25, 15.2, 56.25, 15.2)
  ..lineTo(53, 15.2)
  ..lineTo(53, 23.5)
  ..lineTo(47, 23.5)
  ..lineTo(47, 15.2)
  ..lineTo(43.75, 15.2)
  ..quadraticBezierTo(42.75, 15.2, 42.75, 14.2)
  ..lineTo(42.75, 10.6)
  ..quadraticBezierTo(42.75, 9.6, 43.75, 9.6)
  ..lineTo(47, 9.6)
  ..lineTo(47, 6.5)
  ..quadraticBezierTo(47, 5.5, 48, 5.5)
  ..close()
  ..moveTo(50, 22)
  ..lineTo(53.75, 22.25)
  ..quadraticBezierTo(57.5, 22.5, 60.91, 24.09)
  ..lineTo(63.19, 25.15)
  ..quadraticBezierTo(65, 26, 64.49, 27.93)
  ..lineTo(60.52, 43.01)
  ..quadraticBezierTo(60, 45, 62, 45.5)
  ..lineTo(62.06, 45.51)
  ..quadraticBezierTo(64, 46, 64, 48)
  ..lineTo(64, 50)
  ..quadraticBezierTo(64, 52, 62, 52)
  ..lineTo(58, 52)
  ..lineTo(58.5, 58)
  ..quadraticBezierTo(59, 64, 62.03, 69.2)
  ..lineTo(66, 76)
  ..lineTo(69, 76)
  ..quadraticBezierTo(70.5, 76, 70.5, 77.5)
  ..lineTo(70.5, 81)
  ..lineTo(74.5, 81)
  ..quadraticBezierTo(76, 81, 76, 82.5)
  ..lineTo(76, 87.5)
  ..quadraticBezierTo(76, 90, 73.5, 90)
  ..lineTo(50, 90)
  ..lineTo(26.5, 90)
  ..quadraticBezierTo(24, 90, 24, 87.5)
  ..lineTo(24, 82.5)
  ..quadraticBezierTo(24, 81, 25.5, 81)
  ..lineTo(29.5, 81)
  ..lineTo(29.5, 77.5)
  ..quadraticBezierTo(29.5, 76, 31, 76)
  ..lineTo(34, 76)
  ..lineTo(37.97, 69.2)
  ..quadraticBezierTo(41, 64, 41.5, 58)
  ..lineTo(42, 52)
  ..lineTo(38, 52)
  ..quadraticBezierTo(36, 52, 36, 50)
  ..lineTo(36, 48)
  ..quadraticBezierTo(36, 46, 37.94, 45.51)
  ..lineTo(38, 45.5)
  ..quadraticBezierTo(40, 45, 39.48, 43.01)
  ..lineTo(35.51, 27.93)
  ..quadraticBezierTo(35, 26, 36.81, 25.15)
  ..lineTo(39.09, 24.09)
  ..quadraticBezierTo(42.5, 22.5, 46.25, 22.25)
  ..lineTo(50, 22)
  ..close();

Path _kingLines() => Path()
  ..moveTo(36.2, 30.5)
  ..lineTo(63.8, 30.5)
  ..moveTo(42, 52)
  ..lineTo(58, 52)
  ..moveTo(29.5, 81)
  ..lineTo(70.5, 81);

Path _knightBody() => Path()
  ..moveTo(32, 78)
  ..cubicTo(30, 69.5, 34, 63.5, 42, 59.5)
  ..cubicTo(37, 60.5, 30, 61.5, 25, 61)
  ..cubicTo(21, 60.5, 19, 58.5, 19.5, 56)
  ..lineTo(24.5, 54.5)
  ..lineTo(17.5, 52.5)
  ..cubicTo(15, 51.5, 14.5, 47, 17, 45)
  ..cubicTo(22, 40, 28.5, 32.5, 34.5, 26.5)
  ..cubicTo(37, 23.5, 38.5, 20, 39.5, 16)
  ..lineTo(43.5, 8.5)
  ..cubicTo(47, 11, 49.5, 14, 51, 17.5)
  ..cubicTo(63.5, 17.5, 73.5, 27, 76, 40)
  ..cubicTo(78.5, 53, 77, 66, 72.5, 78)
  ..close()
  ..moveTo(50, 76)
  ..lineTo(69.5, 76)
  ..quadraticBezierTo(71, 76, 71, 77.5)
  ..lineTo(71, 81)
  ..lineTo(73.5, 81)
  ..quadraticBezierTo(75, 81, 75, 82.5)
  ..lineTo(75, 87.5)
  ..quadraticBezierTo(75, 90, 72.5, 90)
  ..lineTo(50, 90)
  ..lineTo(27.5, 90)
  ..quadraticBezierTo(25, 90, 25, 87.5)
  ..lineTo(25, 82.5)
  ..quadraticBezierTo(25, 81, 26.5, 81)
  ..lineTo(29, 81)
  ..lineTo(29, 77.5)
  ..quadraticBezierTo(29, 76, 30.5, 76)
  ..lineTo(50, 76)
  ..close();

Path _knightLines() => Path()
  ..moveTo(53, 23)
  ..cubicTo(61.5, 24.5, 68, 31.5, 70, 41.5)
  ..cubicTo(71.5, 50, 71.5, 58, 69.5, 66)
  ..moveTo(42.5, 59)
  ..cubicTo(46.5, 55, 47, 49, 44, 45)
  ..moveTo(29, 81)
  ..lineTo(71, 81);

Path _knightDots() => Path()
  ..moveTo(33.8, 32.5)
  ..halfArc(39.2, 32.5, 2.7, 2.3)
  ..halfArc(33.8, 32.5, 2.7, 2.3)
  ..close()
  ..moveTo(18.6, 48.5)
  ..halfArc(21.4, 48.5, 1.4)
  ..halfArc(18.6, 48.5, 1.4)
  ..close();
