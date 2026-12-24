import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:plainsimplegames_core/engine/stats.dart';

import '../l10n/app_localizations.dart';
import '../retro/chip_button.dart';
import '../retro/shape.dart';
import '../retro/system_bars.dart';
import 'game_frame.dart';
import 'game_title.dart';
import 'settings.dart';
import 'settings_menu.dart';
import 'stats_panel.dart';
import 'win_card.dart';

/// What the statistics chip shows: the game's blocks, read and reset through its controller.
typedef GameStats = ({
  String resetMessage,
  List<StatsSection> sections,
  Stats Function() read,
  VoidCallback reset,
  double width,
});

/// Every game's screen, built on its [frame] (docs/look.md §8.1): the table ([background]),
/// the [board], and the parts every game shares, which lie in the same place in each: Home,
/// Settings and Statistics, the [title], the win card and a waiting card. A game only adds its
/// own around them: its two chips, its settings rows and statistics blocks, and [extra]
/// widgets it places itself in the free space, the rails included.
///
/// The game's own chips: upright [start] at the bottom left and [end] at the bottom right;
/// sideways [end] at the top of the right rail, above the title, and [start] at the bottom of
/// the left rail, or of the right one with [startOnRight], under a thumb.
///
/// Only one card lies over the table at a time (look.md §8.8): while [inert] (a card is up, or
/// about to be) the settings and statistics chips stay in sight but take no taps. Once the game
/// [ended], [win] rises over the board ([winProgress], or by itself when null) and the game's
/// chips fade out, its own chips taking over (§9).
///
/// A game with more chips than two (Sudoku's toggles) gives them as [middle]: upright between
/// [start] and [end] in the bottom row, sideways in the left rail above [start]. Sideways a game
/// may also fill the right rail under the title with [railContent] (Sudoku's number pad). Both
/// fade out with the game's chips once the game has [ended].
class GameScreen extends StatelessWidget {
  const GameScreen({
    required this.frame,
    required this.name,
    required this.background,
    required this.board,
    required this.title,
    required this.settings,
    required this.settingsRows,
    required this.stats,
    required this.onHome,
    required this.onPress,
    this.start,
    this.end,
    this.startOnRight = false,
    this.wideBoard = false,
    this.inert = false,
    this.ended = false,
    this.win,
    this.winProgress,
    this.waiting,
    this.middle,
    this.railContent,
    this.extra = const [],
    super.key,
  }) : assert(
         middle == null || !startOnRight,
         'the middle chips lie in the left rail, above start',
       );

  final GameFrame frame;

  /// The game's name, the caption of the statistics card.
  final String name;

  final CustomPainter background;

  /// Laid over the whole area between the insets; a game that keeps to its box pads it by
  /// [GameFrame.boardBox].
  final Widget board;

  /// Whether the [board] lies over the system's gesture zones at the sides too, up to
  /// [GameFrame.edgeLeft] and [GameFrame.edgeRight]. It must leave drags that start there to
  /// the system (docs/ARCHITECTURE.md §8).
  final bool wideBoard;

  /// The title and status, a `GameTitle`.
  final Widget title;

  final SettingsController settings;
  final SettingsRows settingsRows;
  final GameStats stats;
  final VoidCallback onHome;

  /// The press sound of every chip on the screen (look.md §10.6).
  final VoidCallback onPress;

  final Widget? start, end;
  final bool startOnRight;
  final bool inert;
  final bool ended;

  /// The win card, shown when not null.
  final Widget? win;

  /// How far the win card has risen; null lets it rise by itself.
  final double? winProgress;

  /// A card asked from the table while the game waits (Minesweeper's slow deal): centred like
  /// a confirmation (§8.8).
  final Widget? waiting;

  /// The game's own chips between [start] and [end]. Upright they lie in the bottom row in the
  /// width the two leave, sideways in the left rail between the shared chips and [start]. They
  /// are not scaled like [start] and [end]: they get the box as constraints and fit themselves
  /// to it, so their chips keep their 44 pt (larger text shrinks the labels in them).
  final Widget? middle;

  /// Sideways: the game's own things in the right rail, from under the title to the rail's
  /// bottom, in that box less [GameFrame.railPad] at the sides and bottom, as constraints.
  /// Upright it isn't shown: the game places those things on its board.
  final Widget? railContent;

  /// The game's own things, each a positioned child of the screen's stack.
  final List<Widget> extra;

  @override
  Widget build(BuildContext context) {
    final f = frame;
    final l10n = AppLocalizations.of(context);
    // Upright Home, settings and Statistics are square icon chips in the top bar; sideways
    // every chip carries its label in the rails, icons in one line (look.md §8.1).
    String? railLabel(String label) => f.sideways ? label : null;
    final home = RetroChipButton(
      semanticLabel: l10n.sessionHome,
      label: railLabel(l10n.sessionHome),
      alignStart: f.sideways,
      icon: const Icon(Icons.home_outlined),
      onPressed: onHome,
    );
    final settingsChip = IgnorePointer(
      ignoring: inert,
      child: SettingsButton(
        inert: inert,
        settings: settings,
        gameRows: settingsRows,
        alignRight: !f.sideways,
        label: railLabel(l10n.sessionSettings),
        alignStart: f.sideways,
      ),
    );
    final statsChip = IgnorePointer(
      ignoring: inert,
      child: RetroChipButton(
        semanticLabel: l10n.sessionStatistics,
        label: railLabel(l10n.sessionStatistics),
        alignStart: f.sideways,
        icon: const StatsIcon(),
        onPressed: () => unawaited(
          showStatsPanel(
            context,
            title: name,
            resetMessage: stats.resetMessage,
            sections: stats.sections,
            read: stats.read,
            reset: stats.reset,
            onPress: onPress,
            width: stats.width,
          ),
        ),
      ),
    );

    Widget table(double progress) {
      // The game's chips fade out as the win card rises (§9).
      final shown = ended ? chipsLeft(progress) : 1.0;
      Widget? fading(Widget? chip) => chip == null || shown <= 0
          ? null
          : IgnorePointer(
              ignoring: ended,
              child: Opacity(opacity: shown, child: chip),
            );
      return Stack(
        fit: StackFit.expand,
        children: [
          Positioned(
            top: f.top,
            left: wideBoard ? f.edgeLeft : f.left,
            right: wideBoard ? f.edgeRight : f.right,
            bottom: f.bottom,
            child: board,
          ),
          ...extra,
          ..._chipsAndTitle(
            home: home,
            settings: settingsChip,
            stats: statsChip,
            shownStart: fading(start),
            shownEnd: fading(end),
            titleHeight: GameTitle.heightFor(MediaQuery.textScalerOf(context)),
            // The game's other chips keep their place while they fade, so nothing moves under
            // the rising card.
            kept: (chip) => chip == null
                ? null
                : IgnorePointer(
                    ignoring: ended,
                    child: Opacity(opacity: shown, child: chip),
                  ),
          ),
          if (win case final card?)
            Positioned.fill(
              // Keyed, so the chips fading out of the stack never remount it mid-rise.
              key: const ValueKey('win'),
              top: f.topBar,
              // Room for the card's edge strip, which paints below its box.
              bottom: f.bottom + RetroShape.edgeWinCard,
              child: WinEntrance(
                progress: progress,
                top: f.winTop,
                child: card,
              ),
            ),
          if (waiting case final card?)
            Positioned.fill(
              child: SafeArea(child: Center(child: card)),
            ),
        ],
      );
    }

    return RetroPressSound(
      onPress: onPress,
      child: RetroSystemBars(
        child: DefaultTextStyle(
          style: const TextStyle(),
          child: CustomPaint(
            painter: background,
            child: switch (winProgress) {
              final progress? => table(progress),
              // Rises when the win card comes, from wherever it is: the stack stays one tree,
              // so the board keeps its state (a zoom) across a win and a new game.
              null => TweenAnimationBuilder<double>(
                tween: Tween(begin: 0, end: win == null ? 0 : 1),
                duration: MediaQuery.disableAnimationsOf(context)
                    ? Duration.zero
                    : winRise,
                builder: (context, progress, _) => table(progress),
              ),
            },
          ),
        ),
      ),
    );
  }

  /// The shared chips and the title, and the game's chips as they show now ([shownStart],
  /// [shownEnd]: null once faded out), each placed on the screen's stack.
  List<Widget> _chipsAndTitle({
    required Widget home,
    required Widget settings,
    required Widget stats,
    required Widget? shownStart,
    required Widget? shownEnd,
    required double titleHeight,
    required Widget? Function(Widget? chip) kept,
  }) {
    final f = frame;
    const chip = GameFrame.chip, gap = GameFrame.chipGap;
    const pad = GameFrame.railPad;
    // Sideways the chips lie in the rails: the rare ones at the top, [start] at the bottom
    // under a thumb, and the title in the right rail, centred under [end]. Every rail chip is
    // as wide as its rail allows, so they line up.
    if (f.rails case (:final left, :final right)) {
      Widget wide(Rect rail, Widget chip) => ConstrainedBox(
        constraints: BoxConstraints(minWidth: rail.width - 2 * pad),
        child: chip,
      );
      final startRail = startOnRight ? right : left;
      // What lies at a rail's top takes it down to [start]'s place, so it never shrinks for it.
      Rect upper(Rect r) => r == startRail
          ? Rect.fromLTRB(r.left, r.top, r.right, r.bottom - chip - gap)
          : r;
      Rect lower(Rect r) =>
          Rect.fromLTRB(r.left, r.bottom - chip - 2 * pad, r.right, r.bottom);
      return [
        f.onBoard(
          upper(left),
          Alignment.topCenter,
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              wide(left, home),
              const SizedBox(height: gap),
              wide(left, settings),
              const SizedBox(height: gap),
              wide(left, stats),
            ],
          ),
        ),
        if (shownEnd case final shown?)
          f.onBoard(upper(right), Alignment.topCenter, wide(right, shown)),
        f.onBoard(
          Rect.fromLTRB(
            right.left,
            // Under the game's chip, even once it has faded out: the title stays put.
            right.top + (end == null ? 0 : pad + chip + GameFrame.titleGap),
            right.right,
            upper(right).bottom,
          ),
          Alignment.topCenter,
          title,
        ),
        if (shownStart case final shown?)
          f.onBoard(
            lower(startRail),
            Alignment.bottomCenter,
            wide(startRail, shown),
          ),
        if (kept(middle) case final chips?)
          _inBox(
            // Under Home, settings and Statistics, above [start]'s place.
            Rect.fromLTRB(
              left.left + pad,
              left.top + 2 * pad + 3 * chip + 2 * gap,
              left.right - pad,
              left.bottom - (start == null ? pad : 2 * pad + chip),
            ),
            Alignment.bottomCenter,
            chips,
          ),
        if (kept(railContent) case final content?)
          _inBox(
            Rect.fromLTRB(
              right.left + pad,
              // As the title lies: under the game's chip, then [railPad] down.
              right.top +
                  (end == null ? 0 : pad + chip + GameFrame.titleGap) +
                  pad +
                  titleHeight +
                  GameFrame.titleGap,
              right.right - pad,
              (startOnRight ? lower(right).top : right.bottom - pad),
            ),
            Alignment.topCenter,
            content,
          ),
      ];
    }
    const inset = GameFrame.homeInset;
    // Upright each game chip keeps to its half, so large text shrinks the labels rather than
    // running one chip into the other.
    final half = f.area.width / 2 - GameFrame.bottomInset - gap / 2;
    return [
      // Between the Home chip and the statistics chip, so large text shrinks the title rather
      // than running it under a chip.
      Positioned(
        top: f.hudTop,
        left: f.left + inset + chip + gap,
        right: f.right + inset + 2 * (chip + gap),
        child: GameFrame.fitted(Alignment.topCenter, title),
      ),
      Positioned(top: f.chipTop, left: f.left + inset, child: home),
      Positioned(top: f.chipTop, right: f.right + inset, child: settings),
      Positioned(
        top: f.chipTop,
        right: f.right + inset + chip + gap,
        child: stats,
      ),
      if (kept(middle) case final chips?)
        // One row: [start] and [end] at their natural width (each shrinking past a quarter of
        // the row), the middle chips in the width between them.
        Positioned(
          left: f.left + GameFrame.bottomInset,
          right: f.right + GameFrame.bottomInset,
          bottom: f.chipsBottom,
          child: LayoutBuilder(
            builder: (context, row) {
              Widget side(Widget? chip, Alignment align) => ConstrainedBox(
                constraints: BoxConstraints(maxWidth: row.maxWidth / 4),
                // Not [GameFrame.fitted]: its Align would take the whole quarter.
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: align,
                  child: kept(chip) ?? const SizedBox.shrink(),
                ),
              );
              return Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  side(start, Alignment.bottomLeft),
                  const SizedBox(width: gap),
                  Expanded(
                    child: Align(
                      alignment: Alignment.bottomCenter,
                      child: chips,
                    ),
                  ),
                  const SizedBox(width: gap),
                  side(end, Alignment.bottomRight),
                ],
              );
            },
          ),
        )
      else ...[
        if (shownStart case final shown?)
          Positioned(
            left: f.left + GameFrame.bottomInset,
            width: half,
            bottom: f.chipsBottom,
            child: GameFrame.fitted(Alignment.bottomLeft, shown),
          ),
        if (shownEnd case final shown?)
          Positioned(
            right: f.right + GameFrame.bottomInset,
            width: half,
            bottom: f.chipsBottom,
            child: GameFrame.fitted(Alignment.bottomRight, shown),
          ),
      ],
    ];
  }

  /// Sideways, [child] at [align] in [box], a rect on the board, laid out in it as constraints
  /// (not scaled); an empty box shows nothing.
  Widget _inBox(Rect box, Alignment align, Widget child) {
    final b = box.shift(Offset(frame.left, frame.top));
    if (b.width <= 0 || b.height <= 0) return const SizedBox.shrink();
    return Positioned.fromRect(
      rect: b,
      child: Align(alignment: align, child: child),
    );
  }
}
