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
/// player confirms. System back, a tap outside and the Close chip close it; while it asks the
/// Reset question, back and a tap outside turn it back to the stats instead. [onPress] is the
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

  /// The card turning from the stats to the Reset question and back: the contents cross-fade
  /// and the card takes the new height (§8.8).
  static const turnDuration = Duration(milliseconds: 160);

  @override
  State<StatsPanel> createState() => _StatsPanelState();
}

class _StatsPanelState extends State<StatsPanel> {
  late Stats _stats = widget.read();

  /// Whether the card shows the Reset question instead of the stats (look.md §8.8: a question
  /// from inside a card is asked on that card).
  bool _asking = false;

  void _answer(bool reset) {
    if (reset) widget.reset();
    setState(() {
      _asking = false;
      _stats = widget.read();
    });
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

    final statsView = Column(
      key: const ValueKey('stats'),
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
              // Quiet, like About on the home screen: rarely wanted, and it asks first.
              flat: true,
              // Nothing to reset: the chip fades (look.md §10.6).
              onPressed: empty ? null : () => setState(() => _asking = true),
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
    );
    final turn = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : StatsPanel.turnDuration;
    final switcher = AnimatedSwitcher(
      duration: turn,
      layoutBuilder: _turnLayout,
      child: _asking
          // A live region, so a screen reader says the question that took the place
          // of the chip it was on (an open dialog names its route the same way).
          ? Semantics(
              key: const ValueKey('reset'),
              liveRegion: true,
              container: true,
              child: ConfirmQuestion(
                question: l10n.klondikeResetTitle,
                message: l10n.klondikeResetMessage,
                action: l10n.klondikeReset,
                onAnswer: _answer,
              ),
            )
          : statsView,
    );
    // While asking, back and a tap outside answer Cancel: they turn the card back to the stats.
    return PopScope(
      canPop: !_asking,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _answer(false);
      },
      child: CustomPaint(
        painter: PrintedCardPainter(colors, radius: RetroShape.radiusLid + 2),
        child: SizedBox(
          width: StatsPanel.width,
          child: Padding(
            padding: const EdgeInsets.all(22),
            // With reduced motion the card just takes its new size (an AnimatedSize can't run
            // at zero duration).
            child: turn == Duration.zero
                ? switcher
                : AnimatedSize(
                    duration: turn,
                    curve: Curves.ease,
                    alignment: Alignment.center,
                    child: switcher,
                  ),
          ),
        ),
      ),
    );
  }
}

/// The card while it turns: only the side coming in sizes the card, so the card eases to its
/// height while the sides cross-fade, and the side going out is laid over it, filling the same
/// size, and takes no taps (a tap during the fade can't reach a chip that is leaving).
Widget _turnLayout(Widget? current, List<Widget> previous) => Stack(
  alignment: Alignment.center,
  children: [
    for (final side in previous)
      Positioned.fill(
        child: IgnorePointer(child: ExcludeSemantics(child: side)),
      ),
    ?current,
  ],
);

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
