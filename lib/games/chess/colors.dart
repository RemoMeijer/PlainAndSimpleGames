import 'package:flutter/widgets.dart';

import '../../retro/colors.dart';

/// Chess's colours (docs/look.md §13.4): its own two wood tones, and the roles it gives the
/// shared tokens of §3.2, by day and by night. They live with the game until a second game
/// needs them (§15.1). One instance per edition, so painters compare them by identity.
@immutable
final class ChessColors {
  ChessColors._(
    this.retro, {
    required this.woodLight,
    required this.woodDark,
    required this.liftedShadow,
  }) : board = _night(retro) ? retro.msTile : retro.paper,
       boardEdge = _night(retro) ? retro.msBevelDark : retro.paperEdge,
       coordinates = _night(retro) ? retro.chrome : retro.hudSoft,
       lastMove = retro.msCircle.withValues(alpha: _night(retro) ? .55 : .85),
       mark = _night(retro)
           ? retro.paper.withValues(alpha: .34)
           : retro.ink.withValues(alpha: .24),
       checkDisc = _night(retro)
           ? retro.sdClash.withValues(alpha: .55)
           : retro.red.withValues(alpha: .5),
       checkCorner = retro.sdClash,
       blackOutline = _night(retro) ? retro.paperEdge : retro.ink;

  /// By day.
  static final light = ChessColors._(
    RetroColors.light,
    woodLight: const Color(0xFFEBD4B0),
    woodDark: const Color(0xFFBC8D60),
    liftedShadow: const Color.fromRGBO(60, 40, 30, .24),
  );

  /// The night edition (§12).
  static final night = ChessColors._(
    RetroColors.night,
    woodLight: const Color(0xFF917A5C),
    woodDark: const Color(0xFF634C38),
    liftedShadow: const Color.fromRGBO(0, 0, 0, .5),
  );

  /// The edition [RetroColors.of] picks for [context].
  static ChessColors of(BuildContext context) => from(RetroColors.of(context));

  /// The edition of [colors].
  static ChessColors from(RetroColors colors) => _night(colors) ? night : light;

  static bool _night(RetroColors colors) =>
      colors.brightness == Brightness.dark;

  /// The shared tokens, for what chess uses as everyone does (the soft shadow, chips).
  final RetroColors retro;

  /// `ch-wood-light` and `ch-wood-dark`: the light and dark squares.
  final Color woodLight;
  final Color woodDark;

  /// The board card, its edge strip and the coordinates printed in its margin.
  final Color board;
  final Color boardEdge;
  final Color coordinates;

  /// The tint of the last move's two squares and of a picked-up piece's square: Butter.
  final Color lastMove;

  /// The move dots and capture rings.
  final Color mark;

  /// The disc under a king in check, and the small corner on its square.
  final Color checkDisc;
  final Color checkCorner;

  /// A piece's soft lamp shadow, resting and picked up (look.md §4.2).
  Color get shadow => retro.shadow;
  final Color liftedShadow;

  /// A white piece: card paper inside an ink outline, inner lines in ink.
  Color get whiteFill => retro.paper;
  Color get whiteOutline => retro.ink;
  Color get whiteLines => retro.ink;

  /// A black piece: ink, its lines in paper; at night the outline is a light rim, so the
  /// piece stays clear of the dark squares (2.0 : 1 without it).
  Color get blackFill => retro.ink;
  final Color blackOutline;
  Color get blackLines => retro.paper;
}
