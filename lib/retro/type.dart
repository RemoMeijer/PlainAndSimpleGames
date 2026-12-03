import 'package:material_ui/material_ui.dart';

/// The type tokens of the look sheet (docs/look.md §5). Styles carry no colour: the widget
/// takes it from [RetroColors] as the sheet's table says (some at reduced opacity). Tracking is
/// absolute in Flutter, so each `letterSpacing` is the font size times the sheet's em value.
/// Labels are upper-cased by the widget, not here.
abstract final class RetroType {
  /// Falls back to the system font until the font file is bundled (look.md §5).
  static const fontFamily = 'Nunito';

  static const _tabular = [FontFeature.tabularFigures()];

  static const wordmark = TextStyle(
    fontFamily: fontFamily,
    fontSize: 12,
    fontWeight: FontWeight.w700,
    letterSpacing: 12 * 0.34,
  );
  static const wordmarkGames = TextStyle(
    fontFamily: fontFamily,
    fontSize: 10,
    fontWeight: FontWeight.w400,
    letterSpacing: 10 * 0.34,
  );
  static const coverTitle = TextStyle(
    fontFamily: fontFamily,
    fontSize: 25,
    fontWeight: FontWeight.w700,
    letterSpacing: 7,
  );

  /// For long titles such as "Minesweeper".
  static const coverTitleLong = TextStyle(
    fontFamily: fontFamily,
    fontSize: 23,
    fontWeight: FontWeight.w700,
    letterSpacing: 5,
  );
  static const coverSubtitle = TextStyle(
    fontFamily: fontFamily,
    fontSize: 10,
    fontWeight: FontWeight.w600,
    letterSpacing: 3,
  );
  static const coverTag = TextStyle(
    fontFamily: fontFamily,
    fontSize: 10,
    fontWeight: FontWeight.w700,
    letterSpacing: 2.5,
  );
  static const playButton = TextStyle(
    fontFamily: fontFamily,
    fontSize: 15,
    fontWeight: FontWeight.w800,
    letterSpacing: 15 * 0.32,
  );
  static const playButtonDisabled = TextStyle(
    fontFamily: fontFamily,
    fontSize: 12,
    fontWeight: FontWeight.w800,
    letterSpacing: 12 * 0.32,
  );
  static const footer = TextStyle(
    fontFamily: fontFamily,
    fontSize: 9.5,
    fontWeight: FontWeight.w400,
    letterSpacing: 9.5 * 0.3,
  );
  static const screenTitle = TextStyle(
    fontFamily: fontFamily,
    fontSize: 12,
    fontWeight: FontWeight(750),
    letterSpacing: 12 * 0.34,
  );
  static const moveCount = TextStyle(
    fontFamily: fontFamily,
    fontSize: 9.5,
    fontWeight: FontWeight.w400,
    letterSpacing: 9.5 * 0.28,
    fontFeatures: _tabular,
  );
  static const chipLabel = TextStyle(
    fontFamily: fontFamily,
    fontSize: 11,
    fontWeight: FontWeight(750),
    letterSpacing: 11 * 0.2,
  );
  static const winCaption = TextStyle(
    fontFamily: fontFamily,
    fontSize: 11,
    fontWeight: FontWeight(750),
    letterSpacing: 11 * 0.36,
  );
  static const winHeadline = TextStyle(
    fontFamily: fontFamily,
    fontSize: 26,
    fontWeight: FontWeight.w800,
    letterSpacing: 26 * 0.02,
  );

  /// Sentences, as on the About page and in a confirmation (look.md §5): not spaced capitals.
  static const body = TextStyle(
    fontFamily: fontFamily,
    fontSize: 14,
    fontWeight: FontWeight.w600,
    letterSpacing: 0,
    height: 1.4,
  );
  static const confirmQuestion = TextStyle(
    fontFamily: fontFamily,
    fontSize: 18,
    fontWeight: FontWeight.w800,
    letterSpacing: 18 * 0.02,
  );
  static const winNumber = TextStyle(
    fontFamily: fontFamily,
    fontSize: 20,
    fontWeight: FontWeight.w800,
    fontFeatures: _tabular,
  );
  static const winNumberLabel = TextStyle(
    fontFamily: fontFamily,
    fontSize: 9,
    fontWeight: FontWeight.w700,
    letterSpacing: 9 * 0.26,
  );

  /// The rank index is sized from the card, not the system text scale (docs/ARCHITECTURE.md §8):
  /// 16 pt at a 48 pt wide card.
  static TextStyle cardRank(double cardWidth) {
    final size = cardWidth * 16 / 48;
    return TextStyle(
      fontFamily: fontFamily,
      fontSize: size,
      fontWeight: FontWeight.w800,
      letterSpacing: size * -0.04,
    );
  }
}
