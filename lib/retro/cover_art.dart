import 'dart:ui';

import 'package:flutter/foundation.dart';

/// What a game brings to its cover on the home screen (docs/look.md §7.2, §13.1): its cover
/// colours, its subtitle and player tag, and its line drawing. Everything else on a cover is
/// the same for every game, and drawn by [RetroCover].
///
/// A game hands out one instance per token set and language: the cover's paints are cached
/// and it repaints by the instance's identity.
@immutable
class CoverArt {
  const CoverArt({
    required this.face,
    required this.edge,
    required this.circle,
    required this.title,
    required this.line,
    required this.glow,
    required this.subtitle,
    required this.players,
    required this.drawing,
  });

  /// The game's `cover`, `cover-edge`, `circle`, `title` and `line` tokens.
  final Color face;
  final Color edge;
  final Color circle;
  final Color title;

  /// Painted at 50 % opacity.
  final Color line;

  /// The night halo; transparent for a cover without one (§12).
  final Color glow;

  /// In normal case, from the ARB files; the cover upper-cases them.
  final String subtitle;
  final String players;

  /// Paints the game's line drawing inside the cover's big circle, whose bounds are given.
  final void Function(Canvas canvas, Rect circle) drawing;
}
