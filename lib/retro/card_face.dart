import 'package:flutter/widgets.dart';

import 'card_drawings.dart';
import 'colors.dart';
import 'grain.dart';
import 'type.dart';

/// The rank labels of the corner indices, laid out once per label, colour and card size and then
/// reused by every card and frame (look.md §15.2, docs/ARCHITECTURE.md §9).
abstract final class CardRankText {
  static final _laidOut = <(String, Color), TextPainter>{};
  static double _cardWidth = 0;

  /// [label] in [color], in the card-rank style for a card [cardWidth] wide (look.md §5).
  static TextPainter of(String label, Color color, double cardWidth) {
    // Every screen paints one card size at a time, so only that size is kept: a resize drops
    // the old painters instead of collecting one set per size.
    if (cardWidth != _cardWidth) {
      for (final painter in _laidOut.values) {
        painter.dispose();
      }
      _laidOut.clear();
      _cardWidth = cardWidth;
    }
    return _laidOut[(label, color)] ??= TextPainter(
      text: TextSpan(
        text: label,
        style: RetroType.cardRank(cardWidth).copyWith(
          color: color,
          // A line exactly one font size tall, so the index's height is known from the card.
          height: 1,
          leadingDistribution: TextLeadingDistribution.even,
        ),
      ),
      textDirection: TextDirection.ltr,
      // Card indices are sized from the card, not the system text scale (docs/ARCHITECTURE.md §8).
      textScaler: TextScaler.noScaling,
      maxLines: 1,
    )..layout();
  }
}

/// Where the corner index sits on a card of [size] (look.md §6.2): the top left of the rank
/// label, and the box of the corner suit, 0.25 w square, as far in from the top right as the
/// rank is from the left.
({Offset rank, Rect suit}) cardIndex(Size size) {
  final w = size.width;
  final inset = 4 * cardPoint(size);
  return (
    rank: Offset(inset, size.height * 3 / 68),
    suit: Rect.fromLTWH(w - inset - w / 4, inset, w / 4, w / 4),
  );
}

/// A card face of look.md §6.2: paper with its grain, edge strip and resting shadow, the corner
/// index, and a tinted disc holding one pip or a court drawing.
class CardFacePainter extends CustomPainter {
  CardFacePainter({
    required this.rank,
    required this.suit,
    required this.rankLabel,
    required this.colors,
    this.lift = 0,
    this.shadow = true,
  }) : super(repaint: RetroGrain.tile);

  /// 0 ace, 1 two, …, 10 jack, 11 queen, 12 king.
  final int rank;

  /// 0 clubs, 1 diamonds, 2 hearts, 3 spades (see [suitPaths]).
  final int suit;

  /// The rank in the corner, from the ARB files: it differs per language.
  final String rankLabel;
  final RetroColors colors;

  /// How far the card is lifted off the table, 0–1: its shadow (look.md §4.2, §10.1).
  final double lift;

  /// Whether the card casts a shadow; the cascade's trails and a card lying on another of its
  /// pile have none (§4.2).
  final bool shadow;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    cardSurface(
      colors,
      size,
      back: false,
    ).paint(canvas, cardOutline(size), lift: lift, shadow: shadow);

    final red = suit == 1 || suit == 2;
    final ink = red ? colors.red : colors.ink;
    final index = cardIndex(size);
    CardRankText.of(rankLabel, ink, w).paint(canvas, index.rank);
    paintSuit(canvas, suit, index.suit, ink);

    final discRadius = w * 0.3125;
    final centre = Offset(w / 2, size.height * 0.40 + discRadius);
    canvas.drawCircle(
      centre,
      discRadius,
      _fill..color = red ? colors.tintRed : colors.tintBlack,
    );
    if (rank >= 10) {
      final box = Rect.fromCenter(
        center: centre,
        width: w * 22 / 48,
        height: w * 22 / 48,
      );
      paintCourt(canvas, rank, box, ink);
    } else {
      final box = Rect.fromCenter(center: centre, width: w / 3, height: w / 3);
      paintSuit(canvas, suit, box, ink);
    }
  }

  @override
  bool shouldRepaint(CardFacePainter old) =>
      old.rank != rank ||
      old.suit != suit ||
      old.rankLabel != rankLabel ||
      old.lift != lift ||
      old.shadow != shadow ||
      !identical(old.colors, colors);
}

// Painting is single-threaded, so one fill serves every card (docs/ARCHITECTURE.md §9: reuse Paint).
final _fill = Paint();
