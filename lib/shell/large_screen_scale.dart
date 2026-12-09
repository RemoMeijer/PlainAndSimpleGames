import 'package:material_ui/material_ui.dart';

/// Phones up to this shortest side (dp) are drawn as they are.
const double phoneShortestSide = 460;

/// The most a large screen scales the app up.
const double maxLargeScreenScale = 1.3;

/// How much bigger the app is drawn on a screen whose shortest side is [shortestSide] dp: 1 on
/// a phone, growing with the screen to [maxLargeScreenScale] (a 7" tablet and up).
double largeScreenScale(double shortestSide) =>
    (shortestSide / phoneShortestSide).clamp(1.0, maxLargeScreenScale);

/// Draws [child] [largeScreenScale] times bigger on tablets: the screens lay out on a smaller,
/// phone-like screen (as if sideways on a big phone), so chips, text and cards grow with the
/// tablet instead of floating at phone size. Insets and pixel density are scaled with it, so
/// system bars, gestures and the win cascade's pixel sharpness stay right. On a phone it changes
/// nothing.
class LargeScreenScale extends StatelessWidget {
  const LargeScreenScale({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final scale = largeScreenScale(media.size.shortestSide);
    if (scale == 1) return child;
    final size = media.size / scale;
    return MediaQuery(
      data: media.copyWith(
        size: size,
        devicePixelRatio: media.devicePixelRatio * scale,
        padding: media.padding / scale,
        viewPadding: media.viewPadding / scale,
        viewInsets: media.viewInsets / scale,
        systemGestureInsets: media.systemGestureInsets / scale,
      ),
      child: FittedBox(
        fit: BoxFit.fill,
        child: SizedBox.fromSize(size: size, child: child),
      ),
    );
  }
}
