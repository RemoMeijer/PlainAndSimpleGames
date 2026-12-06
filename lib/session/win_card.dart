import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../l10n/app_localizations.dart';
import '../retro/chip_button.dart';
import '../retro/colors.dart';
import '../retro/printed_card.dart';
import '../retro/shape.dart';
import '../retro/type.dart';

/// One figure of the win card: a [number] over its small [label]. Each game says what it
/// shows (Solitaire: time and moves).
class WinFigure {
  const WinFigure({required this.number, required this.label});

  final String number;
  final String label;
}

/// The printed win card of docs/look.md §9, without the cascade behind it: the game's [title]
/// as a caption, the blush circle with its sun, the [headline], the [figures] side by side, and
/// Home and [againLabel] (the screen's one accent element).
class WinCard extends StatelessWidget {
  const WinCard({
    required this.title,
    required this.headline,
    required this.figures,
    required this.againLabel,
    required this.onHome,
    required this.onAgain,
    super.key,
  });

  final String title;
  final String headline;
  final List<WinFigure> figures;
  final String againLabel;
  final VoidCallback onHome;
  final VoidCallback onAgain;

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
              caps(title, caption),
              const SizedBox(height: 16),
              CustomPaint(size: const Size.square(96), painter: _Sun(colors)),
              const SizedBox(height: 14),
              Text(
                headline,
                style: RetroType.winHeadline.copyWith(color: colors.ink),
              ),
              const SizedBox(height: 8),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (final (i, figure) in figures.indexed) ...[
                    if (i > 0) const SizedBox(width: 28),
                    stat(figure.number, figure.label),
                  ],
                ],
              ),
              const SizedBox(height: 16),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                alignment: WrapAlignment.center,
                children: [
                  RetroChipButton(
                    semanticLabel: l10n.sessionHome,
                    label: l10n.sessionHome,
                    onPressed: onHome,
                  ),
                  RetroChipButton(
                    semanticLabel: againLabel,
                    label: againLabel,
                    accent: true,
                    onPressed: onAgain,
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

/// [ms] as minutes and two-digit seconds, like 0:04 (look.md §9 mockup). Also the stats panel's best time.
String clockText(AppLocalizations l10n, int ms) {
  final seconds = ms ~/ 1000;
  return l10n.sessionClock(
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
/// [top] down its area (see [_WinCardPlace]), shrinking to fit.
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
      delegate: _WinCardPlace(top),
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
class _WinCardPlace extends SingleChildLayoutDelegate {
  const _WinCardPlace(this.top);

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
  bool shouldRelayout(_WinCardPlace old) => old.top != top;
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
