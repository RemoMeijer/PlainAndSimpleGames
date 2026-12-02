import 'package:material_ui/material_ui.dart';

import 'colors.dart';
import 'type.dart';

/// The Material theme for [colors], so dialogs, menus and system UI match the look sheet
/// (docs/look.md §15.1). Game screens paint themselves from the tokens instead.
ThemeData retroTheme(RetroColors colors) {
  return ThemeData(
    colorScheme: ColorScheme(
      brightness: colors.brightness,
      primary: colors.accent,
      onPrimary: colors.onAccent,
      primaryContainer: colors.table,
      onPrimaryContainer: colors.hud,
      secondary: colors.accent,
      onSecondary: colors.onAccent,
      error: colors.red,
      onError: colors.paper,
      // Chips are the app's surfaces that sit on the background; their ink is also readable
      // on `bg`, which Material text uses by default.
      surface: colors.chip,
      onSurface: colors.chipInk,
      onSurfaceVariant: colors.chromeSoft,
      outline: colors.dot,
      shadow: colors.shadow,
    ),
    scaffoldBackgroundColor: colors.bg,
    fontFamily: RetroType.fontFamily,
  );
}
