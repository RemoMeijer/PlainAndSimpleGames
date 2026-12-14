import 'package:flutter/widgets.dart';
import 'package:plainsimplegames_core/games/chess/pieces.dart';

import '../../l10n/app_localizations.dart';
import '../../retro/colors.dart';
import '../../retro/cover_art.dart';
import 'piece_paths.dart';

/// Chess's cover on the home screen (docs/look.md §7.2): a lilac lid with the knight of the
/// drawn piece set in the Butter circle.
///
/// One instance per token set and language, so the cover repaints only when one of them changes.
CoverArt chessCover(BuildContext context) {
  final colors = RetroColors.of(context);
  final l10n = AppLocalizations.of(context);
  return _covers.putIfAbsent((colors, l10n), () => _cover(colors, l10n));
}

final _covers = <(RetroColors, AppLocalizations), CoverArt>{};

/// Provisional: the cover colour is an open point (look.md §17), and the palette's Lilac has no
/// edge tone and no exact night value. These are derived from Lilac `#DDD1EE` (hue 265°) the
/// way Sky's and Sage's covers relate to their pastels: the edge about 0.16 darker and less
/// saturated, the night lid and edge at the lightness of theirs (0.21 and 0.10), the drawing,
/// title and line at their lightness and saturation. The circle is Butter, as Minesweeper's.
/// They move to the token table in `lib/retro/` once the product owner picks the colours.
const _light = (
  face: Color(0xFFDDD1EE),
  edge: Color(0xFFB19ECC),
  draw: Color(0xFF382A4B),
  title: Color(0xFF2C223A),
  line: Color(0xFF927AB3),
);
const _night = (
  face: Color(0xFF332646),
  edge: Color(0xFF191124),
  // The night drawing is the night lid's colour, as Sky's and Sage's are.
  draw: Color(0xFF332646),
  title: Color(0xFFE4DAF1),
  line: Color(0xFF7B639C),
);

CoverArt _cover(RetroColors colors, AppLocalizations l10n) {
  final tones = colors.brightness == Brightness.dark ? _night : _light;
  return CoverArt(
    face: tones.face,
    edge: tones.edge,
    circle: colors.msCircle,
    title: tones.title,
    line: tones.line,
    glow: colors.glow,
    subtitle: l10n.chessCoverSubtitle,
    players: l10n.chessCoverPlayers,
    drawing: (canvas, circle) =>
        _paintKnight(canvas, circle, tones.draw, colors.msCircle),
  );
}

// Painting is single-threaded, so these serve every cover (docs/ARCHITECTURE.md §9: reuse Paint).
final _fill = Paint();
final _stroke = Paint()
  ..style = PaintingStyle.stroke
  ..strokeJoin = StrokeJoin.round
  ..strokeCap = StrokeCap.round;

/// The knight, 124 pt in the sheet's 196 pt circle, as a line drawing: its outline 4 pt wide
/// where it shows (the body is stroked twice that and filled over), its inner lines 3 pt.
void _paintKnight(Canvas canvas, Rect circle, Color ink, Color paper) {
  final scale = circle.width / 196;
  final side = 124 * scale;
  final shape = PieceShape.forSquare(side)[knight]!;
  canvas
    ..save()
    ..translate(circle.center.dx - side / 2, circle.center.dy - side / 2)
    ..drawPath(
      shape.body,
      _stroke
        ..color = ink
        ..strokeWidth = 8 * scale,
    )
    ..drawPath(shape.body, _fill..color = paper)
    ..drawPath(shape.lines, _stroke..strokeWidth = 3 * scale);
  if (shape.dots case final dots?) canvas.drawPath(dots, _fill..color = ink);
  canvas.restore();
}
