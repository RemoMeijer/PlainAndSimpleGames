import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';
import '../../retro/chip_button.dart';
import '../../retro/colors.dart';
import '../../retro/shape.dart';
import '../../retro/surface.dart';
import '../../retro/type.dart';

/// The printed win card of docs/look.md §9, without the cascade behind it: caption, the blush
/// circle with its sun, "Well played", the time and the move count side by side, and Home and
/// Deal again (the screen's one accent element).
class WinCard extends StatelessWidget {
  const WinCard({
    required this.moves,
    required this.timeMs,
    required this.onHome,
    required this.onDealAgain,
    super.key,
  });

  final int moves;

  /// The game's play time, shown as m:ss.
  final int timeMs;
  final VoidCallback onHome;
  final VoidCallback onDealAgain;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = RetroColors.of(context);
    final soft = colors.ink.withValues(alpha: 0.55);
    final caption = RetroType.winCaption.copyWith(color: soft);
    final label = RetroType.winNumberLabel.copyWith(color: soft);
    // Spaced caps: the tracking after the last letter is matched on the left (look.md §5).
    Widget caps(String text, TextStyle style) => Padding(
      padding: EdgeInsets.only(left: style.letterSpacing!),
      child: Text(text.toUpperCase(), style: style),
    );
    Widget stat(String number, String name) => Column(
      children: [
        Text(number, style: RetroType.winNumber.copyWith(color: colors.ink)),
        caps(name, label),
      ],
    );
    return CustomPaint(
      painter: PrintedCardPainter(colors, radius: RetroShape.radiusLid + 2),
      child: SizedBox(
        width: 300,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(22, 26, 22, 22),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              caps(l10n.klondikeTitle, caption),
              const SizedBox(height: 16),
              CustomPaint(size: const Size.square(96), painter: _Sun(colors)),
              const SizedBox(height: 14),
              Text(
                l10n.klondikeWon,
                style: RetroType.winHeadline.copyWith(color: colors.ink),
              ),
              const SizedBox(height: 8),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  stat(_clock(l10n, timeMs), l10n.klondikeWinTime),
                  const SizedBox(width: 28),
                  stat(moves.toString(), l10n.klondikeWinMoves),
                ],
              ),
              const SizedBox(height: 16),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                alignment: WrapAlignment.center,
                children: [
                  RetroChipButton(
                    semanticLabel: l10n.klondikeHome,
                    label: l10n.klondikeHome,
                    onPressed: onHome,
                  ),
                  RetroChipButton(
                    semanticLabel: l10n.klondikeDealAgain,
                    label: l10n.klondikeDealAgain,
                    accent: true,
                    onPressed: onDealAgain,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// [ms] as minutes and two-digit seconds, like 0:04 (look.md §9 mockup).
String _clock(AppLocalizations l10n, int ms) {
  final seconds = ms ~/ 1000;
  return l10n.klondikeWinClock(
    seconds ~/ 60,
    (seconds % 60).toString().padLeft(2, '0'),
  );
}

/// How long the win card takes to rise, and the table's chips to fade out (look.md §9).
const winRise = Duration(milliseconds: 320);
const chipsFade = Duration(milliseconds: 180);

/// How much of the table's chips still shows [progress] of the way through the entrance.
double chipsLeft(double progress) => math.max(
  0,
  1 - progress * winRise.inMicroseconds / chipsFade.inMicroseconds,
);

/// The win card [progress] of the way through its entrance (look.md §9): it rises from 60 pt
/// lower, scale 0.96 → 1.01 → 1, opacity 0 → 1, eased `cubic-bezier(.25,.8,.3,1)`. It lies
/// [top] down its area (see [WinCardPlace]), shrinking to fit.
class WinEntrance extends StatelessWidget {
  const WinEntrance({
    required this.progress,
    required this.top,
    required this.child,
    super.key,
  });

  final double progress;
  final double top;
  final Widget child;

  static const _ease = Cubic(.25, .8, .3, 1);

  @override
  Widget build(BuildContext context) {
    final e = _ease.transform(progress);
    // The 1.01 peak at 70 % of the way is our choice: not given by the sheet (look.md §9).
    final scale = e < .7 ? .96 + .05 * e / .7 : 1.01 - .01 * (e - .7) / .3;
    return CustomSingleChildLayout(
      delegate: WinCardPlace(top),
      child: Opacity(
        opacity: e,
        child: Transform.translate(
          offset: Offset(0, 60 * (1 - e)),
          child: Transform.scale(
            scale: scale,
            child: FittedBox(fit: BoxFit.scaleDown, child: child),
          ),
        ),
      ),
    );
  }
}

/// Puts the win card [top] down its area, or higher where it would not fit, centred across.
class WinCardPlace extends SingleChildLayoutDelegate {
  const WinCardPlace(this.top);

  final double top;

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints constraints) =>
      constraints.loosen();

  @override
  Offset getPositionForChild(Size size, Size childSize) => Offset(
    (size.width - childSize.width) / 2,
    math.max(0, math.min(top, size.height - childSize.height)),
  );

  @override
  bool shouldRelayout(WinCardPlace old) => old.top != top;
}

/// A printed card with [radius]: paper with grain, a 5 pt `paper-edge` strip and the win shadow
/// (§4). The win card, and the settings menu (§8.6).
class PrintedCardPainter extends CustomPainter {
  PrintedCardPainter(this.colors, {required this.radius})
    : _surface = _surfaces[colors] ??= SurfacePaints(
        face: colors.paper,
        edge: colors.paperEdge,
        edgeHeight: RetroShape.edgeWinCard,
        resting: const [
          BoxShadow(
            color: Color.fromRGBO(0, 0, 0, .22),
            offset: Offset(0, 18),
            blurRadius: 30,
          ),
        ],
      );

  static final _surfaces = <RetroColors, SurfacePaints>{};

  final RetroColors colors;
  final double radius;
  final SurfacePaints _surface;

  @override
  void paint(Canvas canvas, Size size) => _surface.paint(
    canvas,
    RRect.fromRectAndRadius(Offset.zero & size, Radius.circular(radius)),
  );

  @override
  bool shouldRepaint(PrintedCardPainter old) =>
      !identical(old.colors, colors) || old.radius != radius;
}

/// The `win-circle` disc with a small sun in `win-draw`: a ring r 15 and eight short rays,
/// stroke 5, in a 100 box drawn 72 pt wide in the 96 pt disc.
class _Sun extends CustomPainter {
  _Sun(this.colors)
    : _disc = Paint()..color = colors.winCircle,
      _line = Paint()
        ..color = colors.winDraw
        ..style = PaintingStyle.stroke
        ..strokeWidth = 5
        ..strokeCap = StrokeCap.round;

  final RetroColors colors;
  final Paint _disc;
  final Paint _line;

  static final _drawing = () {
    final path = Path()
      ..addOval(Rect.fromCircle(center: const Offset(50, 50), radius: 15));
    for (var i = 0; i < 8; i++) {
      final ray = Offset.fromDirection(i * math.pi / 4);
      final from = const Offset(50, 50) + ray * 24;
      final to = const Offset(50, 50) + ray * 33;
      path
        ..moveTo(from.dx, from.dy)
        ..lineTo(to.dx, to.dy);
    }
    return path;
  }();

  @override
  void paint(Canvas canvas, Size size) {
    final centre = size.center(Offset.zero);
    canvas
      ..drawCircle(centre, size.width / 2, _disc)
      ..save()
      ..translate(centre.dx - 36, centre.dy - 36)
      ..scale(0.72)
      ..drawPath(_drawing, _line)
      ..restore();
  }

  @override
  bool shouldRepaint(_Sun old) => !identical(old.colors, colors);
}
