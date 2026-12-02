import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import 'colors.dart';

/// Transparent system bars over a screen that paints itself edge to edge, with icons that read
/// on it: dark on the light look, light on the night edition (docs/look.md §12).
class RetroSystemBars extends StatelessWidget {
  const RetroSystemBars({required this.child, super.key});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final light = RetroColors.of(context).brightness == Brightness.light;
    // The presets disagree on the navigation bar (`.dark` gives it light icons), so both bars
    // are set explicitly.
    final icons = light ? Brightness.dark : Brightness.light;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: (light ? SystemUiOverlayStyle.dark : SystemUiOverlayStyle.light)
          .copyWith(
            statusBarIconBrightness: icons,
            systemNavigationBarIconBrightness: icons,
            statusBarColor: const Color(0x00000000),
            systemNavigationBarColor: const Color(0x00000000),
            systemNavigationBarDividerColor: const Color(0x00000000),
          ),
      child: child,
    );
  }
}
