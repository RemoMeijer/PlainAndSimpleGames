import 'package:flutter/widgets.dart';
import 'package:plainsimplegames_core/games/mines/options.dart';

import '../../l10n/app_localizations.dart';
import '../../retro/colors.dart';
import '../../retro/cover_art.dart';
import '../../retro/type.dart';

/// Minesweeper's cover on the home screen (docs/look.md §7.2): the `ms-*` cover colours and a
/// 3 × 2 block of rounded tiles with a pennant flag and the digits 1 and 2.
///
/// One instance per token set and language, so the cover repaints only when one of them changes.
/// The cover is the same for every board, so [options] is unused.
CoverArt minesCover(BuildContext context, MinesOptions options) {
  final colors = RetroColors.of(context);
  final l10n = AppLocalizations.of(context);
  return _covers.putIfAbsent((colors, l10n), () => _cover(colors, l10n));
}

final _covers = <(RetroColors, AppLocalizations), CoverArt>{};

CoverArt _cover(RetroColors colors, AppLocalizations l10n) {
  final digits = {1: _digit('1', colors.msDraw), 4: _digit('2', colors.msDraw)};
  return CoverArt(
    face: colors.msCover,
    edge: colors.msCoverEdge,
    circle: colors.msCircle,
    title: colors.msTitle,
    line: colors.msLine,
    glow: colors.glow,
    subtitle: l10n.minesCoverSubtitle,
    players: l10n.minesCoverPlayers,
    drawing: (canvas, circle) =>
        _paintTiles(canvas, circle, colors.msDraw, digits),
  );
}

TextPainter _digit(String text, Color color) => TextPainter(
  text: TextSpan(
    text: text,
    style: TextStyle(
      fontFamily: RetroType.fontFamily,
      fontSize: 28,
      fontWeight: FontWeight.w700,
      color: color,
    ),
  ),
  textDirection: TextDirection.ltr,
)..layout();

// Painting is single-threaded, so one fill and one stroke serve every cover (§9: reuse Paint).
final _fill = Paint();
final _stroke = Paint()
  ..style = PaintingStyle.stroke
  ..strokeWidth = 4
  ..strokeJoin = StrokeJoin.round
  ..strokeCap = StrokeCap.round;

const _tile = 40.0;
const _gap = 8.0;

/// Cell 3 holds the flag; the digits sit at the cells of [digits] (0 to 5, row by row).
void _paintTiles(
  Canvas canvas,
  Rect circle,
  Color ink,
  Map<int, TextPainter> digits,
) {
  final scale = circle.width / 196;
  canvas
    ..save()
    ..translate(circle.center.dx, circle.center.dy)
    ..scale(scale);
  _stroke.color = ink;
  _fill.color = ink;
  const width = 3 * _tile + 2 * _gap;
  const height = 2 * _tile + _gap;
  for (var i = 0; i < 6; i++) {
    final origin = Offset(
      -width / 2 + (i % 3) * (_tile + _gap),
      -height / 2 + (i ~/ 3) * (_tile + _gap),
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        origin & const Size.square(_tile),
        const Radius.circular(8),
      ),
      _stroke,
    );
    final centre = origin + const Offset(_tile / 2, _tile / 2);
    final digit = digits[i];
    if (digit != null) {
      digit.paint(canvas, centre - Offset(digit.width, digit.height) / 2);
    } else if (i == 3) {
      _paintFlag(canvas, centre);
    }
  }
  canvas.restore();
}

/// A pennant on a pole, centred on [c].
void _paintFlag(Canvas canvas, Offset c) {
  canvas
    ..drawLine(c + const Offset(-4, -12), c + const Offset(-4, 12), _stroke)
    ..drawPath(
      Path()
        ..moveTo(c.dx - 4, c.dy - 12)
        ..lineTo(c.dx + 11, c.dy - 5)
        ..lineTo(c.dx - 4, c.dy + 2)
        ..close(),
      _fill,
    );
}
