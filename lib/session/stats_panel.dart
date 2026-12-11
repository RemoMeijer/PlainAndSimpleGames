import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:plainsimplegames_core/engine/stats.dart';

import '../l10n/app_localizations.dart';
import '../retro/chip_button.dart';
import '../retro/colors.dart';
import '../retro/printed_card.dart';
import '../retro/shape.dart';
import '../retro/type.dart';
import 'confirm_card.dart';
import 'win_card.dart';

/// One block of the statistics panel: the results [game] recorded under [key] (see
/// `Rules.statsKey`), under a [heading] in the game's words (Solitaire: Draw 1, Draw 3).
///
/// Which rows it has is the game sheet's choice, not the numbers': a Drawn row only for a game
/// that [canDraw], and a Best time row only for one that [keepsBestTime] (a game that keeps
/// one for some keys only, as Minesweeper, shows the row under each, empty where there is none).
class StatsSection {
  const StatsSection({
    required this.heading,
    required this.game,
    required this.key,
    this.canDraw = false,
    this.keepsBestTime = true,
  });

  final String heading;
  final String game;
  final String key;
  final bool canDraw;
  final bool keepsBestTime;
}

/// Shows [StatsPanel] over the table: the [sections] of the stats [read] gives, and [reset]
/// clears them after the player confirms. System back, a tap outside and the Close chip close it; while it asks the
/// Reset question, back and a tap outside turn it back to the stats instead. [onPress] is the
/// screen's press sound (see [overScreen]). [title] and [resetMessage] are the game's name and
/// its words on what the Reset question wipes.
Future<void> showStatsPanel(
  BuildContext context, {
  required String title,
  required String resetMessage,
  required List<StatsSection> sections,
  required Stats Function() read,
  required VoidCallback reset,
  VoidCallback? onPress,
  double width = StatsPanel.defaultWidth,
}) {
  final l10n = AppLocalizations.of(context);
  final over = overScreen(context, onPress: onPress);
  return showGeneralDialog<void>(
    context: context,
    barrierDismissible: true,
    barrierLabel: l10n.sessionStatsClose,
    barrierColor: const Color(0x00000000),
    transitionDuration: const Duration(milliseconds: 160),
    transitionBuilder: (context, animation, _, child) =>
        FadeTransition(opacity: animation, child: child),
    pageBuilder: (context, _, _) => over(
      StatsPanel(
        title: title,
        resetMessage: resetMessage,
        sections: sections,
        read: read,
        reset: reset,
        width: width,
      ),
    ),
  );
}

/// The printed card of the statistics: one block per [sections] entry (game sheet §2), each
/// as games played, games won, games drawn (only for a game that can draw), win rate (won out of
/// played) and best time (only for a game that keeps one). It scrolls when the text is too large
/// for the screen. No charts, no streaks. Reset sits beside Close and asks first (look.md §8.8).
class StatsPanel extends StatefulWidget {
  const StatsPanel({
    required this.title,
    required this.resetMessage,
    required this.sections,
    required this.read,
    required this.reset,
    this.width = StatsPanel.defaultWidth,
    super.key,
  });

  /// The game's name, the caption of the Reset question.
  final String title;
  final String resetMessage;
  final List<StatsSection> sections;

  /// The stats as they are now; read again after a reset.
  final Stats Function() read;

  /// Clears this game's stats.
  final VoidCallback reset;

  /// The card's width; a game with many blocks may ask for a wider one.
  final double width;

  static const defaultWidth = 280.0;

  /// The tallest the card gets on a tall screen (it is also kept to 70 % of the screen).
  static const maxHeight = 560.0;

  /// The card turning from the stats to the Reset question and back: the contents cross-fade
  /// and the card takes the new height (§8.8).
  static const turnDuration = Duration(milliseconds: 160);

  @override
  State<StatsPanel> createState() => _StatsPanelState();
}

class _StatsPanelState extends State<StatsPanel> {
  final _scroll = ScrollController();

  /// How tall the fade at the bottom of the list is.
  static const _fade = 24.0;

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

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
    final empty = widget.sections.every(
      (s) => stats.of(s.game, s.key).played == 0,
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

    Widget block(StatsSection section) {
      final e = stats.of(section.game, section.key);
      final best = e.bestMs;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(section.heading.toUpperCase(), style: caption),
          const SizedBox(height: 4),
          row(l10n.sessionStatsPlayed, '${e.played}'),
          row(l10n.sessionStatsWon, '${e.won}'),
          if (section.canDraw) row(l10n.sessionStatsDrawn, '${e.drawn}'),
          row(
            l10n.sessionStatsWinRate,
            e.played == 0
                ? l10n.sessionStatsNone
                : l10n.sessionStatsPercent((100 * e.won / e.played).floor()),
          ),
          if (section.keepsBestTime)
            row(
              l10n.sessionStatsBestTime,
              best == null ? l10n.sessionStatsNone : clockText(l10n, best),
            ),
        ],
      );
    }

    final statsView = Column(
      key: const ValueKey('stats'),
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(l10n.sessionStatistics.toUpperCase(), style: caption),
        const SizedBox(height: 12),
        Flexible(
          // Always shown while there is more below, so the cut-off block reads as a list to scroll.
          child: RawScrollbar(
            controller: _scroll,
            thumbVisibility: true,
            thickness: 3,
            radius: const Radius.circular(2),
            thumbColor: colors.ink.withValues(alpha: 0.3),
            // The list fades out at the bottom instead of slicing a line in half; the padding
            // lets its last row scroll clear of the fade.
            child: ShaderMask(
              blendMode: BlendMode.dstIn,
              shaderCallback: (rect) => LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: const [Color(0xFF000000), Color(0x00000000)],
                stops: [1 - _fade / rect.height, 1],
              ).createShader(rect),
              child: SingleChildScrollView(
                controller: _scroll,
                padding: const EdgeInsets.only(right: 10, bottom: _fade),
                child: Column(
                  children: [
                    for (final (i, section) in widget.sections.indexed) ...[
                      if (i > 0) const SizedBox(height: 16),
                      block(section),
                    ],
                  ],
                ),
              ),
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
              semanticLabel: l10n.sessionResetStats,
              label: l10n.sessionReset,
              // Quiet, like About on the home screen: rarely wanted, and it asks first.
              flat: true,
              // On the card's paper, not the table: the card's ink (a chip's is light at night).
              flatInk: colors.ink,
              // Nothing to reset: the chip fades (look.md §10.6).
              onPressed: empty ? null : () => setState(() => _asking = true),
            ),
            RetroChipButton(
              semanticLabel: l10n.sessionStatsClose,
              label: l10n.sessionStatsClose,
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
                title: widget.title,
                question: l10n.sessionResetTitle,
                message: widget.resetMessage,
                action: l10n.sessionReset,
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
      // A card on the table, not a page: at most about two thirds of the screen; the list
      // scrolls inside it.
      child: ConstrainedBox(
        constraints: BoxConstraints(
          // On a short screen (sideways) it needs all the height it gets.
          maxHeight: MediaQuery.sizeOf(context).height < 700
              ? double.infinity
              : math.min(
                  StatsPanel.maxHeight,
                  MediaQuery.sizeOf(context).height * 0.7,
                ),
        ),
        child: CustomPaint(
          painter: PrintedCardPainter(colors, radius: RetroShape.radiusLid + 2),
          child: SizedBox(
            width: widget.width,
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
