import 'package:flutter/widgets.dart';

import 'colors.dart';
import 'grain.dart';

/// The printed field under a screen (docs/look.md §4.3, §4.4): flat colour, two huge faint
/// circles that never move, and the paper grain over all of it.
class BackgroundPainter extends CustomPainter {
  /// The home screen: `bg` with two `bg-print` circles.
  BackgroundPainter.home(this.colors)
    : top = 0,
      _circles = ((520.0, -230.0, 420.0), (220.0, 300.0, -60.0)),
      _fill = Paint()..color = colors.bg,
      _print1 = Paint()..color = colors.bgPrint,
      _print2 = Paint()..color = colors.bgPrint,
      super(repaint: RetroGrain.tile);

  /// The Solitaire table: `table` with its two print circles placed below the top bar, [top]
  /// high: 78 pt at the sheet's 390 × 844, more where the status bar or the title needs it.
  BackgroundPainter.table(this.colors, {this.top = topBar})
    : _circles = ((560.0, -250.0, 330.0), (250.0, 235.0, 150.0)),
      _fill = Paint()..color = colors.table,
      _print1 = Paint()..color = colors.tablePrint,
      _print2 = Paint()..color = colors.tablePrint2,
      super(repaint: RetroGrain.tile);

  /// Sudoku's pale sage table (look.md §13.3): `sd-table` with two `sd-table-print` circles,
  /// placed as the Solitaire table's.
  BackgroundPainter.sudoku(this.colors, {this.top = topBar})
    : _circles = ((560.0, -250.0, 330.0), (250.0, 235.0, 150.0)),
      _fill = Paint()..color = colors.sdTable,
      _print1 = Paint()..color = colors.sdTablePrint,
      _print2 = Paint()..color = colors.sdTablePrint,
      super(repaint: RetroGrain.tile);

  /// The height of the board's top bar, which the table circles are placed below (§8.1).
  static const topBar = 78.0;

  /// The width the sheet's circle positions are given at; they scale with the real width.
  static const referenceWidth = 390.0;

  final RetroColors colors;

  /// Where the circles are measured from: the bottom of the top bar on the table.
  final double top;

  /// Diameter, left and top of each circle at [referenceWidth].
  final ((double, double, double), (double, double, double)) _circles;
  final Paint _fill;
  final Paint _print1;
  final Paint _print2;

  @override
  void paint(Canvas canvas, Size size) {
    final field = Offset.zero & size;
    final scale = size.width / referenceWidth;
    canvas
      ..drawRect(field, _fill)
      ..drawCircle(
        _centre(_circles.$1, scale),
        _circles.$1.$1 / 2 * scale,
        _print1,
      )
      ..drawCircle(
        _centre(_circles.$2, scale),
        _circles.$2.$1 / 2 * scale,
        _print2,
      );
    if (RetroGrain.paint case final grain?) canvas.drawRect(field, grain);
  }

  Offset _centre((double, double, double) circle, double scale) {
    final (diameter, left, y) = circle;
    return Offset(
      (left + diameter / 2) * scale,
      top + (y + diameter / 2) * scale,
    );
  }

  @override
  bool shouldRepaint(BackgroundPainter old) =>
      !identical(old.colors, colors) ||
      old._fill.color != _fill.color ||
      old._circles != _circles ||
      old.top != top;
}
