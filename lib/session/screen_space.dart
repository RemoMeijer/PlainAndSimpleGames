import 'package:flutter/widgets.dart';

/// The app's screen as [MediaQuery] measures it. On a tablet the app is drawn bigger
/// (`lib/shell/large_screen_scale.dart`), so global positions, in the device's points, must be
/// brought into this box before they are compared with [MediaQuery]'s sizes and insets.
RenderBox appScreen(BuildContext context) =>
    Overlay.of(context).context.findRenderObject()! as RenderBox;

/// Whether [at] (global) lies in the system's gesture zones at the left and right of the
/// screen: a drag starting there belongs to the system (docs/ARCHITECTURE.md §8).
bool inGestureZone(BuildContext context, Offset at) {
  final x = appScreen(context).globalToLocal(at).dx;
  final insets = MediaQuery.systemGestureInsetsOf(context);
  return x < insets.left || x > MediaQuery.sizeOf(context).width - insets.right;
}
