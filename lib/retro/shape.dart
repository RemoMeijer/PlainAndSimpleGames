/// The shape tokens of the look sheet (docs/look.md §2.1, edge heights from §4.1), in logical
/// pixels. Only three radii exist; the Play button and the win card add to them as the sheet
/// says (`radiusChip + 4`, `radiusLid + 2`).
abstract final class RetroShape {
  /// Card corners scale with the card: 6 pt at a 48 pt wide card.
  static const radiusCardOfWidth = 0.125;
  static const radiusChip = 12.0;
  static const radiusLid = 18.0;

  static const edgeCard = 2.0;
  static const edgeChip = 3.0;
  static const edgePlayButton = 5.0;
  static const edgeWinCard = 5.0;
  static const edgeCover = 6.0;

  static const spacing = 4.0;
  static const minTouchTarget = 44.0;
}
