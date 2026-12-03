import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../l10n/app_localizations.dart';
import '../platform/storage.dart';
import '../registry.dart' show GameEntry;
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

  void _open(GameEntry<Object?, Object?, Object?, Object?> entry) {
    final duration = _reducedMotion
        ? Duration.zero
        : HomeScreen.transitionDuration;
    unawaited(
      Navigator.of(context).push(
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
      ),
    );
  }

  void _openAbout() {
    final duration = _reducedMotion
        ? Duration.zero
        : HomeScreen.transitionDuration;
    unawaited(
      Navigator.of(context).push(
        PageRouteBuilder<void>(
          transitionDuration: duration,
          reverseTransitionDuration: duration,
          pageBuilder: (context, _, _) => const AboutScreen(),
          transitionsBuilder: (context, animation, _, child) =>
              FadeTransition(opacity: animation, child: child),
        ),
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

  @override
  Widget build(BuildContext context) {
    final colors = RetroColors.of(context);
    final l10n = AppLocalizations.of(context);
    final padding = MediaQuery.paddingOf(context);
    final entries = _entries;
    return RetroSystemBars(
      child: RetroPressSound(
        onPress: () => widget.sound.play(SoundEffect.press),
        child: CustomPaint(
          painter: BackgroundPainter.home(colors),
          // Not a Material Scaffold: this screen paints itself (§15.1). The style only replaces
          // the app's fallback text style, so every Text below sets its own.
          child: DefaultTextStyle(
            style: const TextStyle(fontFamily: RetroType.fontFamily),
            child: Column(
              children: [
                // At 390 × 844 every position below is the sheet's (§7.1): the pager takes the
                // slack, so it is 470 tall there and shrinks the cover on shorter screens. The
                // minimum heights keep the layout independent of the font's line height.
                SizedBox(height: padding.top + 11),
                ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: _wordmarkHeight),
                  child: _Wordmark(colors: colors, label: l10n.shellAppTitle),
                ),
                Expanded(
                  child: entries.isEmpty
                      ? Center(
                          child: Text(
                            l10n.shellNoGames,
                            textAlign: TextAlign.center,
                            style: RetroType.chipLabel.copyWith(
                              color: colors.chromeSoft,
                            ),
                          ),
                        )
                      : Focus(
                          autofocus: true,
                          onKeyEvent: (node, event) =>
                              _onKey(node, event, entries.length),
                          child: _pager(entries, l10n),
                        ),
                ),
                if (entries.isNotEmpty) ...[
                  // One page has no dots (§7.4); the row keeps its place so Play doesn't move.
                  SizedBox(
                    height: RetroShape.minTouchTarget,
                    child: entries.length > 1
                        ? _dots(entries.length, colors, l10n)
                        : null,
                  ),
                  const SizedBox(height: 18),
                  ValueListenableBuilder(
                    valueListenable: _page,
                    builder: (context, page, _) {
                      final entry = entries[math.min(page, entries.length - 1)];
                      return FractionallySizedBox(
                        widthFactor:
                            RetroCover.width / BackgroundPainter.referenceWidth,
                        child: PlayButton(
                          label: l10n.shellPlay,
                          semanticLabel: l10n.shellPlayGame(entry.title(l10n)),
                          onPressed: () => _open(entry),
                        ),
                      );
                    },
                  ),
                ],
                // The quiet About chip sits in the gap above the promise, so nothing else moves.
                SizedBox(
                  height: 75,
                  child: Center(
                    child: RetroChipButton(
                      semanticLabel: l10n.shellAbout,
                      label: l10n.shellAbout,
                      flat: true,
                      onPressed: _openAbout,
                    ),
                  ),
                ),
                ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: _footerHeight),
                  child: _SmallCaps(
                    l10n.shellPromise,
                    RetroType.footer.copyWith(color: colors.chromeSoft),
                  ),
                ),
                SizedBox(height: math.max(padding.bottom, 34)),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _pager(
    List<GameEntry<Object?, Object?, Object?, Object?>> entries,
    AppLocalizations l10n,
  ) {
    final maxWidth =
        MediaQuery.sizeOf(context).width *
        RetroCover.width /
        BackgroundPainter.referenceWidth;
    return PageView.builder(
      controller: _pages,
      itemCount: entries.length,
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
            _cover(context, entries, index, maxWidth, l10n),
      ),
    );
  }

  Widget _cover(
    BuildContext context,
    List<GameEntry<Object?, Object?, Object?, Object?>> entries,
    int index,
    double maxWidth,
    AppLocalizations l10n,
  ) {
    final entry = entries[index];
    final art = entry.cover(context, widget.settings);
    final title = entry.title(l10n);
    return Padding(
      // The cover's top is 22 pt into the page and the page is 470 tall (§7.1); on taller
      // screens the room goes below the cover, on shorter ones the cover shrinks.
      padding: const EdgeInsets.only(top: 22, bottom: 48),
      child: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: maxWidth),
          child: AspectRatio(
            aspectRatio: RetroCover.width / RetroCover.height,
            child: Pressable(
              semanticLabel: l10n.shellCoverLabel(title, art.subtitle),
              pressDuration: Pressable.coverPressDuration,
              onPressed: () => _open(entry),
              builder: (press) => RetroCover(
                art: art,
                title: title,
                number: l10n.shellCoverNumber(index + 1),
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

/// From the wordmark dot's top (11 below the status bar) to the pager's top at 128 (§7.1).
const _wordmarkHeight = 70.0;

/// One line of the 9.5 pt footer in Nunito, whose bottom sits 34 above the screen's.
const _footerHeight = 13.0;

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
