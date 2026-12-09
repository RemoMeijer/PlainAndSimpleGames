import 'package:flutter/widgets.dart';

import '../../l10n/app_localizations.dart';
import '../../retro/colors.dart';
import '../../retro/cover_art.dart';
import '../../retro/type.dart';

/// Sudoku's cover on the home screen (docs/look.md §7.2): the `sd-*` sage colours (§3.1) and a
/// 3 × 3 grid with a few digits. Release builds show it as "coming soon" (§7.4) until the game
/// moves to the registry's shipped games.
///
/// One instance per token set and language, so the cover repaints only when one of them changes.
CoverArt sudokuCover(BuildContext context) {
  final colors = RetroColors.of(context);
  final l10n = AppLocalizations.of(context);
  return _covers.putIfAbsent((colors, l10n), () => _cover(colors, l10n));
}

final _covers = <(RetroColors, AppLocalizations), CoverArt>{};

CoverArt _cover(RetroColors colors, AppLocalizations l10n) {
  final digits = [
    for (final (cell, digit) in _digits) (cell, _digit(digit, colors.sdDraw)),
  ];
  return CoverArt(
    face: colors.sdCover,
    edge: colors.sdCoverEdge,
    circle: colors.sdCircle,
    title: colors.sdTitle,
    line: colors.sdLine,
    glow: colors.glow,
    subtitle: l10n.sudokuCoverSubtitle,
    players: l10n.sudokuCoverPlayers,
    drawing: (canvas, circle) =>
        _paintGrid(canvas, circle, colors.sdDraw, digits),
  );
}

/// The digits and the cells (0 to 8, row by row) they sit in.
const _digits = [(0, '5'), (2, '3'), (4, '8'), (6, '1'), (8, '7')];

TextPainter _digit(String text, Color color) => TextPainter(
  text: TextSpan(
    text: text,
    style: TextStyle(
      fontFamily: RetroType.fontFamily,
      fontSize: 26,
      fontWeight: FontWeight.w700,
      color: color,
    ),
  ),
  textDirection: TextDirection.ltr,
)..layout();

// Painting is single-threaded, so one stroke serves every cover (§9: reuse Paint).
final _stroke = Paint()
  ..style = PaintingStyle.stroke
  ..strokeJoin = StrokeJoin.round
  ..strokeCap = StrokeCap.round;

/// A 120 pt grid in the sheet's 196 pt circle: a 4 pt outline and 2 pt lines between the cells.
void _paintGrid(
  Canvas canvas,
  Rect circle,
  Color ink,
  List<(int, TextPainter)> digits,
) {
  final scale = circle.width / 196;
  const side = 120.0;
  const cell = side / 3;
  canvas
    ..save()
    ..translate(circle.center.dx, circle.center.dy)
    ..scale(scale);
  _stroke
    ..color = ink
    ..strokeWidth = 2;
  for (var i = 1; i < 3; i++) {
    final at = -side / 2 + i * cell;
    canvas
      ..drawLine(Offset(at, -side / 2), Offset(at, side / 2), _stroke)
      ..drawLine(Offset(-side / 2, at), Offset(side / 2, at), _stroke);
  }
  _stroke.strokeWidth = 4;
  canvas.drawRRect(
    RRect.fromRectAndRadius(
      Rect.fromCenter(center: Offset.zero, width: side, height: side),
      const Radius.circular(9),
    ),
    _stroke,
  );
  for (final (index, painter) in digits) {
    final centre = Offset(
      -side / 2 + (index % 3 + 0.5) * cell,
      -side / 2 + (index ~/ 3 + 0.5) * cell,
    );
    painter.paint(canvas, centre - Offset(painter.width, painter.height) / 2);
  }
  canvas.restore();
}
