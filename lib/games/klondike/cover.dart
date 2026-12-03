import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:plainsimplegames_core/games/klondike/options.dart';

import '../../l10n/app_localizations.dart';
import '../../retro/card_drawings.dart';
import '../../retro/colors.dart';
import '../../retro/cover_art.dart';

/// Solitaire's cover on the home screen (docs/look.md §7.2): the `sol-*` colours and two
/// overlapping cards, a spade on the left one and a heart on the right one.
///
/// Its subtitle names the draw count of [options], the default a new game gets.
///
/// One instance per token set, language and draw count, so the cover repaints only when one
/// of them changes.
CoverArt klondikeCover(BuildContext context, KlondikeOptions options) {
  final colors = RetroColors.of(context);
  final l10n = AppLocalizations.of(context);
  return _covers.putIfAbsent((
    colors,
    l10n,
    options.draw,
  ), () => _cover(colors, l10n, options.draw));
}

final _covers = <(RetroColors, AppLocalizations, DrawCount), CoverArt>{};

CoverArt _cover(RetroColors colors, AppLocalizations l10n, DrawCount draw) {
  return CoverArt(
    face: colors.solCover,
    edge: colors.solCoverEdge,
    circle: colors.solCircle,
    title: colors.solTitle,
    line: colors.solLine,
    glow: colors.glow,
    subtitle: switch (draw) {
      DrawCount.one => l10n.klondikeCoverSubtitle,
      DrawCount.three => l10n.klondikeCoverSubtitleDrawThree,
    },
    players: l10n.klondikeCoverPlayers,
    drawing: (canvas, circle) => _paintCards(canvas, circle, colors),
  );
}

// Painting is single-threaded, so one fill and one stroke serve every cover (§9: reuse Paint).
final _fill = Paint();
final _stroke = Paint()
  ..style = PaintingStyle.stroke
  ..strokeWidth = 4
  ..strokeJoin = StrokeJoin.round;

/// The two cards in the sheet's 196 pt circle, placed as in the mockup: centres relative to the
/// circle's centre, angle, and the suit (its path, centre on the card and size).
void _paintCards(Canvas canvas, Rect circle, RetroColors colors) {
  final scale = circle.width / 196;
  for (final (offset, degrees, suit, suitCentre, suitSize) in [
    (const Offset(-30, -15), -14.0, _spades, const Offset(-14, -20), 14.0),
    (const Offset(18, -11), 9.0, _hearts, const Offset(0, -7), 24.0),
  ]) {
    canvas
      ..save()
      ..translate(
        circle.center.dx + offset.dx * scale,
        circle.center.dy + offset.dy * scale,
      )
      ..scale(scale)
      ..rotate(degrees * math.pi / 180);
    final card = RRect.fromRectAndRadius(
      Rect.fromCenter(center: Offset.zero, width: 62, height: 88),
      const Radius.circular(9),
    );
    _fill.color = colors.solCircle;
    _stroke.color = colors.solDraw;
    canvas
      ..drawRRect(card, _fill)
      ..drawRRect(card, _stroke);
    paintSuit(
      canvas,
      suit,
      Rect.fromCenter(center: suitCentre, width: suitSize, height: suitSize),
      colors.solDraw,
    );
    canvas.restore();
  }
}

/// Suit indices of [suitPaths].
const _hearts = 2;
const _spades = 3;
