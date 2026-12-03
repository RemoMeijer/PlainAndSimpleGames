import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:plainsimplegames_core/engine/stats.dart';
import 'package:plainsimplegames_core/games/klondike/options.dart';
import 'package:plainsimplegames_core/games/klondike/rules.dart';

import '../../l10n/app_localizations.dart';
import '../../retro/chip_button.dart';
import '../../retro/colors.dart';
import '../../retro/printed_card.dart';
import '../../retro/shape.dart';
import '../../retro/type.dart';
import 'confirm_card.dart';
import 'win_card.dart';

/// Shows [StatsPanel] over the table: the stats [read] gives, and [reset] clears them after the
/// player confirms. System back, a tap outside and the Close chip all close it. [onPress] is the
/// screen's press sound (see [overScreen]).
Future<void> showStatsPanel(
  BuildContext context, {
  required Stats Function() read,
  required VoidCallback reset,
  VoidCallback? onPress,
}) {
  final l10n = AppLocalizations.of(context);
  final over = overScreen(context, onPress: onPress);
  return showGeneralDialog<void>(
    context: context,
    barrierDismissible: true,
    barrierLabel: l10n.klondikeStatsClose,
    barrierColor: const Color(0x00000000),
    transitionDuration: const Duration(milliseconds: 160),
    transitionBuilder: (context, animation, _, child) =>
        FadeTransition(opacity: animation, child: child),
    pageBuilder: (context, _, _) => over(StatsPanel(read: read, reset: reset)),
  );
}

/// The printed card of the statistics: the results of Draw 1 and Draw 3 (game sheet §2), each
/// as games played, games won, win rate and best time. It scrolls when the text is too large
/// for the screen. No charts, no streaks. Reset sits beside Close and asks first (look.md §8.8).
class StatsPanel extends StatefulWidget {
  const StatsPanel({required this.read, required this.reset, super.key});

  /// The stats as they are now; read again after a reset.
  final Stats Function() read;

  /// Clears this game's stats.
  final VoidCallback reset;

  static const width = 280.0;

  @override
  State<StatsPanel> createState() => _StatsPanelState();
}

class _StatsPanelState extends State<StatsPanel> {
  late Stats _stats = widget.read();

  Future<void> _reset() async {
    if (!await confirmResetStats(context) || !mounted) return;
    widget.reset();
    setState(() => _stats = widget.read());
  }

  @override
  Widget build(BuildContext context) {
    final stats = _stats;
    final l10n = AppLocalizations.of(context);
    final colors = RetroColors.of(context);
    final soft = colors.ink.withValues(alpha: 0.55);
    final caption = RetroType.winCaption.copyWith(color: soft);
    final label = RetroType.chipLabel.copyWith(color: colors.ink);
    final number = RetroType.winNumber.copyWith(color: colors.ink);
    const game = KlondikeRules();
    final empty = DrawCount.values.every(
      (draw) =>
          stats
              .of(game.id, game.statsKey(KlondikeOptions(draw: draw)))
              .played ==
          0,
    );

    Widget row(String name, String value) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Expanded(child: Text(name.toUpperCase(), style: label)),
          const SizedBox(width: 12),
          Text(value, style: number),
        ],
      ),
    );

    Widget block(String heading, DrawCount draw) {
      final e = stats.of(game.id, game.statsKey(KlondikeOptions(draw: draw)));
      final best = e.bestMs;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(heading.toUpperCase(), style: caption),
          const SizedBox(height: 4),
          row(l10n.klondikeStatsPlayed, '${e.played}'),
          row(l10n.klondikeStatsWon, '${e.won}'),
          row(
            l10n.klondikeStatsWinRate,
            e.played == 0
                ? l10n.klondikeStatsNone
                : l10n.klondikeStatsPercent((100 * e.won / e.played).floor()),
          ),
          row(
            l10n.klondikeStatsBestTime,
            best == null ? l10n.klondikeStatsNone : clockText(l10n, best),
          ),
        ],
      );
    }

    return CustomPaint(
      painter: PrintedCardPainter(colors, radius: RetroShape.radiusLid + 2),
      child: SizedBox(
        width: StatsPanel.width,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(22, 22, 22, 22),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(l10n.klondikeStatistics.toUpperCase(), style: caption),
              const SizedBox(height: 12),
              Flexible(
                child: SingleChildScrollView(
                  child: Column(
                    children: [
                      block(l10n.klondikeStatsDraw1, DrawCount.one),
                      const SizedBox(height: 16),
                      block(l10n.klondikeStatsDraw3, DrawCount.three),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                alignment: WrapAlignment.center,
                children: [
                  RetroChipButton(
                    semanticLabel: l10n.klondikeResetStats,
                    label: l10n.klondikeReset,
                    // Nothing to reset: the chip fades (look.md §10.6).
                    onPressed: empty ? null : () => unawaited(_reset()),
                  ),
                  RetroChipButton(
                    semanticLabel: l10n.klondikeStatsClose,
                    label: l10n.klondikeStatsClose,
                    accent: true,
                    onPressed: () => Navigator.pop(context),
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

/// The statistics chip's icon: three bars drawn in code, in the colour and size the chip gives
/// its icons (like the settings chip's icon).
class StatsIcon extends StatelessWidget {
  const StatsIcon({super.key});

  @override
  Widget build(BuildContext context) {
    final icon = IconTheme.of(context);
    final size = icon.size ?? 18;
    return Semantics(
      excludeSemantics: true,
      child: CustomPaint(
        size: Size.square(size),
        painter: _BarsPainter(icon.color ?? const Color(0xFF000000)),
      ),
    );
  }
}

class _BarsPainter extends CustomPainter {
  _BarsPainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = color;
    final w = size.width / 6;
    // Short, tall, middle: bars on a common baseline, as Material's `bar_chart`.
    const heights = [.5, 1.0, .72];
    for (var i = 0; i < 3; i++) {
      final h = size.height * .8 * heights[i];
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(
            size.width * .1 + i * 1.7 * w,
            size.height * .9 - h,
            w,
            h,
          ),
          Radius.circular(w / 3),
        ),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_BarsPainter old) => old.color != color;
}
