import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../l10n/app_localizations.dart';
import '../platform/storage.dart';
import '../registry.dart' show ComingSoonEntry, GameEntry;
import '../registry.dart' as registry;
import '../platform/sound.dart';
import '../retro/background.dart';
import '../retro/chip_button.dart';
import '../retro/colors.dart';
import '../retro/cover.dart';
import '../retro/shape.dart';
import '../retro/system_bars.dart';
import '../retro/type.dart';
import '../session/settings.dart';
import '../session/sound_effects.dart';
import '../session/stats.dart';
import 'about_screen.dart';
import 'play_button.dart';

/// The home screen (docs/look.md §7): the wordmark, one printed cover per game paged sideways
/// with page dots, and one big Play button that opens the game whose cover is shown.
///
/// The lists default to the registry's; [debugGames] is only used in debug builds. Both are
/// parameters so widget tests can pass fake entries.
class HomeScreen extends StatefulWidget {
  const HomeScreen({
    super.key,
    required this.storage,
    required this.settings,
    required this.stats,
    required this.sound,
    this.games,
    this.debugGames,
    this.comingSoon,
  });

  /// Where the games are saved, passed on to each game it opens.
  final AppStorage storage;

  /// The player's settings, passed on to each game it opens.
  final SettingsController settings;

  /// Where the games' results are recorded, passed on to each game it opens.
  final StatsController stats;

  /// The app's sounds: this screen's own (look.md §10.6, §10.7), passed on to each game.
  final SoundEffects sound;

  /// The games to show; the registry's [registry.games] when null.
  final List<GameEntry<Object?, Object?, Object?, Object?>>? games;

  /// Games still being built, shown after [games]; when null, the registry's
  /// [registry.debugGames] in debug builds and none otherwise.
  final List<GameEntry<Object?, Object?, Object?, Object?>>? debugGames;

  /// Games not out yet, shown last as covers that open nothing; the registry's
  /// [registry.comingSoon] when null.
  final List<ComingSoonEntry>? comingSoon;

  /// Dots resize and recolour in 180 ms (§10.7); a dot tap or an arrow key pages as fast.
  static const pageDuration = Duration(milliseconds: 180);

  /// Home ↔ game cross-fade (§10.8).
  static const transitionDuration = Duration(milliseconds: 180);

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final _pages = PageController();

  /// The page shown; the dots and the Play button follow it without rebuilding the pager.
  final _page = ValueNotifier(0);

  /// Turning the phone moves the pager between the upright and the side-by-side layout; this
  /// key moves its state along, so the cover shown stays the one the dots and Play name.
  final _pagerKey = GlobalKey();

  @override
  void dispose() {
    _pages.dispose();
    _page.dispose();
    super.dispose();
  }

  List<GameEntry<Object?, Object?, Object?, Object?>> get _entries => [
    ...widget.games ?? registry.games,
    ...widget.debugGames ?? (kDebugMode ? registry.debugGames : const []),
  ];

  /// A game shown as itself (a debug game in a debug build) is not also shown as coming soon.
  List<ComingSoonEntry> get _soon {
    final shown = {for (final entry in _entries) entry.id};
    return [
      for (final soon in widget.comingSoon ?? registry.comingSoon)
        if (!shown.contains(soon.id)) soon,
    ];
  }

  bool get _reducedMotion => MediaQuery.disableAnimationsOf(context);

  void _show(int page) {
    if (_reducedMotion) {
      _pages.jumpToPage(page);
    } else {
      unawaited(
        _pages.animateToPage(
          page,
          duration: HomeScreen.pageDuration,
          curve: Curves.ease,
        ),
      );
    }
  }

  /// True while a page opened from here is up, until its exit transition has ended. A cover and
  /// Play each act 110 ms after their tap (§10.6), so both pressed at once would otherwise open
  /// the game twice, two sessions on one save. The future of `push` completes when the pop
  /// starts, too early: the first game's controller is still alive and saving until the route
  /// is disposed, which is when `completed` fires.
  bool _covered = false;

  void _push(TransitionRoute<void> route) {
    if (_covered) return;
    _covered = true;
    unawaited(Navigator.of(context).push(route));
    unawaited(route.completed.whenComplete(() => _covered = false));
  }

  void _open(GameEntry<Object?, Object?, Object?, Object?> entry) {
    final duration = _reducedMotion
        ? Duration.zero
        : HomeScreen.transitionDuration;
    _push(
      PageRouteBuilder<void>(
        transitionDuration: duration,
        reverseTransitionDuration: duration,
        pageBuilder: (context, _, _) => entry.open(
          widget.storage,
          widget.settings,
          widget.stats,
          widget.sound,
        ),
        transitionsBuilder: (context, animation, _, child) => FadeTransition(
          opacity: animation,
          child: ScaleTransition(
            scale: Tween(begin: 0.985, end: 1.0).animate(animation),
            child: child,
          ),
        ),
      ),
    );
  }

  void _openAbout() {
    final duration = _reducedMotion
        ? Duration.zero
        : HomeScreen.transitionDuration;
    _push(
      PageRouteBuilder<void>(
        transitionDuration: duration,
        reverseTransitionDuration: duration,
        pageBuilder: (context, _, _) => const AboutScreen(),
        transitionsBuilder: (context, animation, _, child) =>
            FadeTransition(opacity: animation, child: child),
      ),
    );
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent event, int count) {
    if (event is! KeyDownEvent) return KeyEventResult.ignored;
    final page = _page.value;
    final next = switch (event.logicalKey) {
      LogicalKeyboardKey.arrowLeft => page - 1,
      LogicalKeyboardKey.arrowRight => page + 1,
      _ => null,
    };
    if (next == null || next < 0 || next >= count) {
      return KeyEventResult.ignored;
    }
    _show(next);
    return KeyEventResult.handled;
  }

  /// Home lies side by side (§7.5) when that gives the bigger cover: on a phone held sideways
  /// the upright column leaves the cover no room at all.
  static bool _sideBySide(Size size, EdgeInsets padding) {
    const share = RetroCover.width / BackgroundPainter.referenceWidth;
    const aspect = RetroCover.width / RetroCover.height;
    final upright = math.min(
      size.width * share,
      (size.height -
              padding.top -
              math.max(padding.bottom, _footerBottom) -
              _uprightChrome) *
          aspect,
    );
    final side = math.min(
      (size.width - padding.horizontal) / 2 * share,
      (size.height - padding.vertical - _sideCoverTop - _sideCoverBottom) *
          aspect,
    );
    return side > upright;
  }

  @override
  Widget build(BuildContext context) {
    final colors = RetroColors.of(context);
    final l10n = AppLocalizations.of(context);
    final padding = MediaQuery.paddingOf(context);
    final side = _sideBySide(MediaQuery.sizeOf(context), padding);
    final entries = _entries;
    final soon = _soon;
    final count = entries.length + soon.length;
    final pager = count == 0
        ? Center(
            child: Text(
              l10n.shellNoGames,
              textAlign: TextAlign.center,
              style: RetroType.chipLabel.copyWith(color: colors.chromeSoft),
            ),
          )
        : Focus(
            key: _pagerKey,
            autofocus: true,
            onKeyEvent: (node, event) => _onKey(node, event, count),
            child: _pager(entries, soon, l10n, side: side),
          );
    final wordmark = _Wordmark(colors: colors, label: l10n.shellAppTitle);
    // One page has no dots (§7.4); the row keeps its place so Play doesn't move.
    final dots = SizedBox(
      height: RetroShape.minTouchTarget,
      child: count > 1 ? _dots(count, colors, l10n) : null,
    );
    final play = _play(entries, count, l10n, colors);
    final about = RetroChipButton(
      semanticLabel: l10n.shellAbout,
      label: l10n.shellAbout,
      flat: true,
      onPressed: _openAbout,
    );
    final footer = _SmallCaps(
      l10n.shellPromise,
      RetroType.footer.copyWith(color: colors.chromeSoft),
    );
    return RetroSystemBars(
      child: RetroPressSound(
        onPress: () => widget.sound.play(SoundEffect.press),
        child: CustomPaint(
          painter: BackgroundPainter.home(colors),
          // Not a Material Scaffold: this screen paints itself (§15.1). The style only replaces
          // the app's fallback text style, so every Text below sets its own.
          child: DefaultTextStyle(
            style: const TextStyle(fontFamily: RetroType.fontFamily),
            child: side
                ? Padding(
                    padding: padding,
                    child: Row(
                      children: [
                        // The pager paints unclipped (the cover's shadow reaches below its
                        // page), so side by side a dragged neighbour would slide in under
                        // the other half: clip that edge only. At the outer edge a cover
                        // slides on off the screen, through a camera cutout too.
                        Expanded(
                          child: ClipRect(
                            clipper: _InnerEdgeOnly(Directionality.of(context)),
                            child: pager,
                          ),
                        ),
                        Expanded(
                          child: _sideColumn(
                            wordmark: wordmark,
                            play: count > 0 ? (dots: dots, play: play) : null,
                            about: about,
                            footer: footer,
                          ),
                        ),
                      ],
                    ),
                  )
                : Column(
                    children: [
                      // At 390 × 844 every position below is the sheet's (§7.1): the pager
                      // takes the slack, so it is 470 tall there and shrinks the cover on
                      // shorter screens. The minimum heights keep the layout independent of
                      // the font's line height.
                      SizedBox(height: padding.top + _wordmarkTop),
                      ConstrainedBox(
                        constraints: const BoxConstraints(
                          minHeight: _wordmarkHeight,
                        ),
                        child: wordmark,
                      ),
                      Expanded(child: pager),
                      if (count > 0) ...[
                        dots,
                        const SizedBox(height: _playGap),
                        FractionallySizedBox(
                          widthFactor:
                              RetroCover.width /
                              BackgroundPainter.referenceWidth,
                          child: play,
                        ),
                      ],
                      // The quiet About chip sits in the gap above the promise, so nothing
                      // else moves.
                      SizedBox(
                        height: _aboutHeight,
                        child: Center(child: about),
                      ),
                      ConstrainedBox(
                        constraints: const BoxConstraints(
                          minHeight: _footerHeight,
                        ),
                        child: footer,
                      ),
                      SizedBox(height: math.max(padding.bottom, _footerBottom)),
                    ],
                  ),
          ),
        ),
      ),
    );
  }

  /// Side by side, the right half (§7.5): the wordmark, then dots, Play and About together, then
  /// the promise, spread evenly over the height. Large text on a short phone can make the column
  /// taller than the screen; it then shrinks as a whole rather than run off it.
  Widget _sideColumn({
    required Widget wordmark,
    required ({Widget dots, Widget play})? play,
    required Widget about,
    required Widget footer,
  }) => LayoutBuilder(
    builder: (context, box) => FittedBox(
      fit: BoxFit.scaleDown,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          minWidth: box.maxWidth,
          maxWidth: box.maxWidth,
          minHeight: box.maxHeight,
        ),
        child: Padding(
          // Kept even when the column shrinks, so the promise never touches the screen's edge.
          padding: const EdgeInsets.symmetric(vertical: _sideMargin),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              wordmark,
              Column(
                children: [
                  if (play != null) ...[
                    play.dots,
                    const SizedBox(height: _playGap),
                    SizedBox(
                      width: math.min(
                        RetroCover.width,
                        box.maxWidth - 2 * _sideMargin,
                      ),
                      child: play.play,
                    ),
                    const SizedBox(height: _sideMargin),
                  ],
                  about,
                ],
              ),
              footer,
            ],
          ),
        ),
      ),
    ),
  );

  /// Play under a released game's cover, or "Coming soon" under one that is not out yet; it
  /// fills the width its parent gives it.
  Widget _play(
    List<GameEntry<Object?, Object?, Object?, Object?>> entries,
    int count,
    AppLocalizations l10n,
    RetroColors colors,
  ) => ValueListenableBuilder(
    valueListenable: _page,
    builder: (context, page, _) {
      page = math.min(page, count - 1);
      return page >= entries.length
          ? _ComingSoonLabel(
              label: l10n.shellComingSoon,
              color: colors.chromeSoft,
            )
          : PlayButton(
              label: l10n.shellPlay,
              semanticLabel: l10n.shellPlayGame(entries[page].title(l10n)),
              onPressed: () => _open(entries[page]),
            );
    },
  );

  Widget _pager(
    List<GameEntry<Object?, Object?, Object?, Object?>> entries,
    List<ComingSoonEntry> soon,
    AppLocalizations l10n, {
    required bool side,
  }) {
    final size = MediaQuery.sizeOf(context);
    final width = side
        ? (size.width - MediaQuery.paddingOf(context).horizontal) / 2
        : size.width;
    final maxWidth =
        width * RetroCover.width / BackgroundPainter.referenceWidth;
    return PageView.builder(
      controller: _pages,
      itemCount: entries.length + soon.length,
      onPageChanged: (page) {
        _page.value = page;
        widget.sound.play(SoundEffect.flip);
      },
      // The cover's shadow and edge reach below the page.
      clipBehavior: Clip.none,
      // A cover may name the game's default options, which its settings menu changes.
      itemBuilder: (context, index) => ListenableBuilder(
        listenable: widget.settings,
        builder: (context, _) =>
            _cover(context, entries, soon, index, maxWidth, l10n, side: side),
      ),
    );
  }

  Widget _cover(
    BuildContext context,
    List<GameEntry<Object?, Object?, Object?, Object?>> entries,
    List<ComingSoonEntry> soon,
    int index,
    double maxWidth,
    AppLocalizations l10n, {
    required bool side,
  }) {
    final entry = index < entries.length ? entries[index] : null;
    final upcoming = entry == null ? soon[index - entries.length] : null;
    final art = entry != null
        ? entry.cover(context, widget.settings)
        : upcoming!.cover(context);
    final title = entry != null ? entry.title(l10n) : upcoming!.title(l10n);
    final number = l10n.shellCoverNumber(index + 1);
    return Padding(
      // Upright, the cover's top is 22 pt into the page and the page is 470 tall (§7.1); on
      // taller screens the room goes below the cover, on shorter ones the cover shrinks. Side by
      // side it is as tall as its half allows (§7.5).
      padding: side
          ? const EdgeInsets.only(top: _sideCoverTop, bottom: _sideCoverBottom)
          : const EdgeInsets.only(top: _coverTop, bottom: _coverBottom),
      child: Align(
        alignment: side ? Alignment.center : Alignment.topCenter,
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: maxWidth),
          child: AspectRatio(
            aspectRatio: RetroCover.width / RetroCover.height,
            // A cover that is not out yet is a picture: it does not press and opens nothing.
            child: entry == null
                ? Semantics(
                    label: l10n.shellComingSoonGame(title),
                    excludeSemantics: true,
                    child: RetroCover(
                      art: art,
                      title: title,
                      number: number,
                      press: kAlwaysDismissedAnimation,
                    ),
                  )
                : Pressable(
                    semanticLabel: l10n.shellCoverLabel(title, art.subtitle),
                    pressDuration: Pressable.coverPressDuration,
                    onPressed: () => _open(entry),
                    builder: (press) => RetroCover(
                      art: art,
                      title: title,
                      number: number,
                      press: press,
                    ),
                  ),
          ),
        ),
      ),
    );
  }

  Widget _dots(int count, RetroColors colors, AppLocalizations l10n) {
    final duration = _reducedMotion ? Duration.zero : HomeScreen.pageDuration;
    return ValueListenableBuilder(
      valueListenable: _page,
      builder: (context, page, _) => Row(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var i = 0; i < count; i++)
            Semantics(
              button: true,
              selected: i == page,
              label: l10n.shellPage(i + 1, count),
              onTap: () => _show(i),
              excludeSemantics: true,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => _show(i),
                child: Padding(
                  // 8 pt between the dots; the dot 16 pt into the 44 pt tap row (§7.1).
                  padding: const EdgeInsets.fromLTRB(4, 16, 4, 20),
                  child: AnimatedOpacity(
                    duration: duration,
                    curve: Curves.ease,
                    // The mockup's other dots are faded, about 60 %.
                    opacity: i == page ? 1 : 0.6,
                    child: AnimatedContainer(
                      duration: duration,
                      curve: Curves.ease,
                      width: i == page ? 24 : 8,
                      decoration: BoxDecoration(
                        color: i == page ? colors.dotOn : colors.dot,
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// What takes Play's place under a cover that is not out yet: the same height, so nothing moves.
class _ComingSoonLabel extends StatelessWidget {
  const _ComingSoonLabel({required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: PlayButton.height,
    child: Center(
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: _SmallCaps(label, RetroType.chipLabel.copyWith(color: color)),
      ),
    ),
  );
}

/// The wordmark dot's top below the status bar, upright (§7.1).
const _wordmarkTop = 11.0;

/// From the wordmark dot's top (11 below the status bar) to the pager's top at 128 (§7.1).
const _wordmarkHeight = 70.0;

/// Upright, the cover's top is 22 into the page and its bottom 48 above the page dots (§7.1).
const _coverTop = 22.0;
const _coverBottom = 48.0;

/// From the page dots to Play (§7.1).
const _playGap = 18.0;

/// The About chip's row: the gap between Play and the promise (§7.1).
const _aboutHeight = 75.0;

/// One line of the 9.5 pt footer in Nunito, whose bottom sits 34 above the screen's.
const _footerHeight = 13.0;
const _footerBottom = 34.0;

/// Everything upright that is not the cover or a safe-area inset, top to bottom.
const _uprightChrome =
    _wordmarkTop +
    _wordmarkHeight +
    _coverTop +
    _coverBottom +
    RetroShape.minTouchTarget +
    _playGap +
    PlayButton.height +
    _aboutHeight +
    _footerHeight;

/// Side by side, the cover's room above and below in its half; below holds its shadow (§7.5).
const _sideCoverTop = 16.0;
const _sideCoverBottom = 32.0;

/// Side by side, the room above and below the right half's column, beside Play and between
/// Play and About (§7.5).
const _sideMargin = 12.0;

/// The dot and the two lines of "Plain & Simple Games" (§5, §7.1).
class _Wordmark extends StatelessWidget {
  const _Wordmark({required this.colors, required this.label});

  final RetroColors colors;
  final String label;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Semantics(
      header: true,
      label: label,
      excludeSemantics: true,
      child: Column(
        children: [
          Container(
            width: 22,
            height: 22,
            decoration: BoxDecoration(
              color: colors.mark,
              shape: BoxShape.circle,
              boxShadow: [
                // The sheet's `0 2 0 chip-edge`: a crisp edge, and the night halo (§12).
                BoxShadow(color: colors.chipEdge, offset: const Offset(0, 2)),
                BoxShadow(color: colors.glow, blurRadius: 30),
              ],
            ),
          ),
          const SizedBox(height: 10),
          _SmallCaps(
            l10n.shellWordmark,
            RetroType.wordmark.copyWith(color: colors.chrome),
          ),
          const SizedBox(height: 4),
          _SmallCaps(
            l10n.shellWordmarkGames,
            RetroType.wordmarkGames.copyWith(color: colors.chromeSoft),
          ),
        ],
      ),
    );
  }
}

/// A centred label in spaced capitals (§5).
class _SmallCaps extends StatelessWidget {
  const _SmallCaps(this.text, this.style);

  final String text;
  final TextStyle style;

  @override
  Widget build(BuildContext context) => Padding(
    // Tracking adds space after the last letter; the same on the left keeps it centred.
    padding: EdgeInsets.only(left: style.letterSpacing!),
    child: Text(text.toUpperCase(), style: style, textAlign: TextAlign.center),
  );
}

/// Clips only at the pager's inner edge, the one it shares with the other half (the right
/// one, left to right), leaving the outer edge and room above and below open.
class _InnerEdgeOnly extends CustomClipper<Rect> {
  const _InnerEdgeOnly(this.direction);

  final TextDirection direction;

  @override
  Rect getClip(Size size) => direction == TextDirection.ltr
      ? Rect.fromLTRB(-size.width, -size.height, size.width, 2 * size.height)
      : Rect.fromLTRB(0, -size.height, 2 * size.width, 2 * size.height);

  @override
  bool shouldReclip(_InnerEdgeOnly oldClipper) =>
      oldClipper.direction != direction;
}
