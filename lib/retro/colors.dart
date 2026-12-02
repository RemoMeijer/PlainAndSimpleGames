import 'package:material_ui/material_ui.dart';

/// Every colour token of the look sheet (docs/look.md §3.2), one instance for the light look
/// and one for the night edition. Painters compare the instance by identity in `shouldRepaint`.
@immutable
class RetroColors {
  const RetroColors._({
    required this.brightness,
    required this.bg,
    required this.bgPrint,
    required this.chrome,
    required this.chromeSoft,
    required this.chip,
    required this.chipEdge,
    required this.chipInk,
    required this.accent,
    required this.accentEdge,
    required this.onAccent,
    required this.dot,
    required this.dotOn,
    required this.shadow,
    required this.glow,
    required this.paper,
    required this.paperEdge,
    required this.ink,
    required this.red,
    required this.tintBlack,
    required this.tintRed,
    required this.table,
    required this.tablePrint,
    required this.tablePrint2,
    required this.slot,
    required this.slotMark,
    required this.hud,
    required this.hudSoft,
    required this.back,
    required this.backEdge,
    required this.backLine,
    required this.backMark,
    required this.solCover,
    required this.solCoverEdge,
    required this.solCircle,
    required this.solDraw,
    required this.solTitle,
    required this.solLine,
    required this.winCircle,
    required this.winDraw,
    required this.msCover,
    required this.msCoverEdge,
    required this.msCircle,
    required this.msDraw,
    required this.msTitle,
    required this.msLine,
  });

  /// The night edition follows the system's dark mode (look.md §15.1).
  static RetroColors of(BuildContext context) =>
      MediaQuery.platformBrightnessOf(context) == Brightness.dark
      ? night
      : light;

  /// Light or dark, for the Material theme built from these tokens.
  final Brightness brightness;

  // App chrome.
  final Color bg;
  final Color bgPrint;
  final Color chrome;
  final Color chromeSoft;
  final Color chip;
  final Color chipEdge;
  final Color chipInk;
  final Color accent;
  final Color accentEdge;
  final Color onAccent;
  final Color dot;
  final Color dotOn;
  final Color shadow;
  final Color glow;

  /// The sheet defines `mark` as equal to `sol-circle`.
  Color get mark => solCircle;

  // Cards.
  final Color paper;
  final Color paperEdge;
  final Color ink;
  final Color red;
  final Color tintBlack;
  final Color tintRed;

  // Solitaire.
  final Color table;
  final Color tablePrint;
  final Color tablePrint2;
  final Color slot;
  final Color slotMark;
  final Color hud;
  final Color hudSoft;
  final Color back;
  final Color backEdge;

  /// Painted at 55 % opacity.
  final Color backLine;
  final Color backMark;
  final Color solCover;
  final Color solCoverEdge;
  final Color solCircle;
  final Color solDraw;
  final Color solTitle;

  /// Painted at 50 % opacity.
  final Color solLine;
  final Color winCircle;
  final Color winDraw;

  // Minesweeper (cover only).
  final Color msCover;
  final Color msCoverEdge;
  final Color msCircle;
  final Color msDraw;
  final Color msTitle;
  final Color msLine;

  static const light = RetroColors._(
    brightness: Brightness.light,
    bg: Color(0xFFF5EDE5),
    bgPrint: Color(0xFFEDE0D5),
    chrome: Color(0xFF4A3C39),
    // The sheet's footnote 1: darkened from the mockup's #93807A for contrast.
    chromeSoft: Color(0xFF705E58),
    chip: Color(0xFFFFFCF6),
    chipEdge: Color(0xFFD8C5B8),
    chipInk: Color(0xFF4A3C39),
    accent: Color(0xFF2D6A66),
    accentEdge: Color(0xFF1C4643),
    onAccent: Color(0xFFFFFCF6),
    dot: Color(0xFFCDB8AD),
    dotOn: Color(0xFF4A3C39),
    shadow: Color.fromRGBO(112, 72, 56, .16),
    glow: Color(0x00000000),
    paper: Color(0xFFFFFCF6),
    paperEdge: Color(0xFFDCCCBE),
    ink: Color(0xFF23252A),
    red: Color(0xFFBC3240),
    tintBlack: Color(0xFFD5E8E2),
    tintRed: Color(0xFFF9DCD6),
    table: Color(0xFFEEDDD3),
    tablePrint: Color(0xFFE6CFC3),
    tablePrint2: Color(0xFFEAD6CB),
    slot: Color(0xFFE5CEC1),
    slotMark: Color(0xFFC9AC9E),
    hud: Color(0xFF4A3C39),
    hudSoft: Color(0xFF705E58),
    back: Color(0xFF2D6A66),
    backEdge: Color(0xFF1C4643),
    backLine: Color(0xFFF7E4DC),
    backMark: Color(0xFFF2C2BB),
    solCover: Color(0xFF2D6A66),
    solCoverEdge: Color(0xFF1C4643),
    solCircle: Color(0xFFF2C2BB),
    solDraw: Color(0xFF1F4E4B),
    solTitle: Color(0xFFFFF6EF),
    solLine: Color(0xFFF2C2BB),
    winCircle: Color(0xFFF2C2BB),
    winDraw: Color(0xFF2D6A66),
    msCover: Color(0xFFCADDF0),
    msCoverEdge: Color(0xFF97B3CF),
    msCircle: Color(0xFFF5E4B0),
    msDraw: Color(0xFF2A3A4C),
    msTitle: Color(0xFF24313F),
    msLine: Color(0xFF7F9DBC),
  );

  static const night = RetroColors._(
    brightness: Brightness.dark,
    bg: Color(0xFF12151C),
    bgPrint: Color(0xFF181D27),
    chrome: Color(0xFFEBDDD4),
    chromeSoft: Color(0xFF7F8B98),
    chip: Color(0xFF222A35),
    chipEdge: Color(0xFF0B0E13),
    chipInk: Color(0xFFEBDDD4),
    accent: Color(0xFF7CC8BD),
    accentEdge: Color(0xFF3B8379),
    onAccent: Color(0xFF0F2421),
    dot: Color(0xFF2E3846),
    dotOn: Color(0xFFEBDDD4),
    shadow: Color.fromRGBO(0, 0, 0, .42),
    glow: Color.fromRGBO(243, 182, 174, .18),
    paper: Color(0xFFEAE3D6),
    paperEdge: Color(0xFF8B8174),
    ink: Color(0xFF1E2025),
    red: Color(0xFFAE2D3A),
    tintBlack: Color(0xFFC9E0DA),
    tintRed: Color(0xFFF2CDC6),
    table: Color(0xFF181F28),
    tablePrint: Color(0xFF1E2733),
    tablePrint2: Color(0xFF1B232E),
    slot: Color(0xFF121820),
    slotMark: Color(0xFF2F3B48),
    hud: Color(0xFFEBDDD4),
    hudSoft: Color(0xFF7F8B98),
    back: Color(0xFF22504C),
    backEdge: Color(0xFF0F2C2A),
    backLine: Color(0xFFF3B6AE),
    backMark: Color(0xFFF3B6AE),
    solCover: Color(0xFF1F4744),
    solCoverEdge: Color(0xFF0D2422),
    solCircle: Color(0xFFF3B6AE),
    solDraw: Color(0xFF173836),
    solTitle: Color(0xFFF6E9E1),
    solLine: Color(0xFFF3B6AE),
    winCircle: Color(0xFFF3B6AE),
    winDraw: Color(0xFF22504C),
    msCover: Color(0xFF22324A),
    msCoverEdge: Color(0xFF0F1826),
    msCircle: Color(0xFFEAD79C),
    msDraw: Color(0xFF22324A),
    msTitle: Color(0xFFDCE8F5),
    msLine: Color(0xFF5D7DA3),
  );
}
