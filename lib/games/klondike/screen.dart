import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:plainsimplegames_core/engine/rules.dart';
import 'package:plainsimplegames_core/games/klondike/deal.dart';
import 'package:plainsimplegames_core/games/klondike/move.dart';
import 'package:plainsimplegames_core/games/klondike/options.dart';
import 'package:plainsimplegames_core/games/klondike/state.dart';

import '../../l10n/app_localizations.dart';
import '../../platform/sound.dart';
import '../../retro/background.dart';
import '../../retro/chip_button.dart';
import '../../retro/colors.dart';
import '../../retro/shape.dart';
import '../../retro/system_bars.dart';
import '../../session/confirm_card.dart';
import '../../session/session_controller.dart';
import '../../session/settings.dart';
import '../../session/settings_menu.dart';
import '../../session/sound_effects.dart';
import '../../session/stats_panel.dart';
import '../../session/win_card.dart';
import 'board.dart';
import 'cascade.dart';
import 'drag.dart';
import 'frame.dart';
import 'hud.dart';
import 'input.dart';
import 'motion.dart';
import 'prefs.dart';
import 'sounds.dart';

typedef KlondikeController =
    SessionController<
      KlondikeOptions,
      KlondikeDeal,
      KlondikeState,
      KlondikeMove
    >;

/// The Solitaire screen of docs/look.md §8 (rules: docs/games/klondike.md §7–§10): the printed
/// table, the title and move count, the chips lying on it (Home, settings, Undo, Deal again; no
/// Redo or Restart, C12) and the win card once the game is won, with the sounds of §11.
///
/// It only listens to [controller] (docs/ARCHITECTURE.md §8), which `SessionHost` owns. Its
/// constructor fits `GameEntry`'s screen function: `KlondikeScreen.new`.
class KlondikeScreen extends StatefulWidget {
  const KlondikeScreen(this.controller, this.settings, this.sound, {super.key});

  final KlondikeController controller;

  final SettingsController settings;

  final SoundEffects sound;

  @override
  State<KlondikeScreen> createState() => _KlondikeScreenState();
}

class _KlondikeScreenState extends State<KlondikeScreen>
    with TickerProviderStateMixin {
  late final BoardMotion _motion = BoardMotion(
    vsync: this,
    shown: widget.controller.state,
  );

  /// The win card's entrance and the table chips fading out (look.md §9).
  late final _win = AnimationController(
    vsync: this,
    duration: winRise,
    value: _won ? 1 : 0,
  );

  late final BoardSounds _sounds;

  /// The cards bouncing off the foundations once the game is won (look.md §9).
  late final _cascade = Cascade(
    vsync: this,
    onBounce: () => widget.sound.play(SoundEffect.win),
    onRise: () => _showWin(rise: true),
  );

  KlondikeController get _game => widget.controller;

  /// The side of the stock and the waste: a screen preference, so a change applies at once,
  /// to the game on screen too (docs/look.md §8.6).
  late DeckSide _deck = widget.settings.prefsFor(klondikePrefs).deck;

  /// Once the last card has arrived, not while the finish still sends cards home.
  bool get _won => _game.outcome == Outcome.won && !_motion.isMoving;

  /// docs/ARCHITECTURE.md §9: no animation when the system asks for reduced motion.
  bool get _animate => !MediaQuery.disableAnimationsOf(context);

  @override
  void initState() {
    super.initState();
    _game.addListener(_onGameChanged);
    widget.settings.addListener(_onSettingsChanged);
    _motion.addListener(_onMotion);
    _sounds = BoardSounds(_motion, widget.sound);
  }

  /// A fresh game is dealt by hand when its screen opens (look.md §10.4); a started one shows
  /// its board at once. Here rather than in [initState], which can't ask for reduced motion.
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_opened) return;
    _opened = true;
    if (!_game.started) _deal(null);
  }

  bool _opened = false;

  @override
  void dispose() {
    _game.removeListener(_onGameChanged);
    widget.settings.removeListener(_onSettingsChanged);
    _sounds.dispose();
    _motion.dispose();
    _win.dispose();
    _cascade.dispose();
    super.dispose();
  }

  /// Once the game is won and its cards are home the cascade starts (look.md §9, §10.9).
  void _onMotion() {
    if (!_won) {
      if (_cascade.flight != null) _cascade.clear();
      if (!_win.isDismissed) _win.value = 0;
    } else if (_win.isDismissed && _cascade.flight == null) {
      _animate
          ? _cascade.start(context, _game.state, _game.seed, deck: _deck)
          : _showWin(rise: false);
    }
  }

  /// A tap anywhere during the cascade stops it and shows the win card at once (look.md §9).
  void _skip() {
    if (_cascade.skip()) _showWin(rise: false);
  }

  void _showWin({required bool rise}) {
    if (_win.isDismissed) widget.sound.play(SoundEffect.place);
    rise ? unawaited(_win.forward()) : _win.value = 1;
  }

  /// The board takes a new deck side at once; the cards jump to their new places.
  void _onSettingsChanged() {
    final deck = widget.settings.prefsFor(klondikePrefs).deck;
    if (deck != _deck) setState(() => _deck = deck);
  }

  /// Every change of the game is shown at once and the chips updated. When the change came
  /// from this screen and has steps to animate, the action starts them right afterwards, before
  /// the next frame, so the jump is never seen.
  void _onGameChanged() {
    _motion.show(_game.state);
    setState(() {});
  }

  /// Ends a group that may still be playing by showing the controller's state, and returns it:
  /// every input acts on the board the controller holds, never on one half-way through.
  KlondikeState _settle() {
    _motion.show(_game.state);
    return _game.state;
  }

  void _onCardTap(int card) {
    if (_motion.isDealing) return;
    final state = _settle();
    final at = locate(state, card);
    // The cascade may have carried the card to a place where it takes no tap.
    if (at == null || !isTappable(state, at.pile, at.index)) return;
    final group = tapGroup(state, at.pile, at.index);
    if (group != null) {
      _play(state, group);
    } else {
      _refuse({...state.piles[at.pile].skip(at.index)});
    }
  }

  /// Where every tap without a legal move ends up: [cards] shake (look.md §8.5, §10.5). The
  /// "can't" sound belongs here; it plays with reduced motion too.
  void _refuse(Set<int> cards) {
    widget.sound.play(SoundEffect.cant);
    if (_animate) _motion.shake(cards);
  }

  void _onStockTap() {
    if (_motion.isDealing) return;
    final state = _settle();
    // Null only when the stock and the waste are both empty, or when the cascade the tap cut
    // short won the game: nothing to shake either way.
    if (tapGroup(state, stockPile, 0) case final group?) _play(state, group);
  }

  /// A drop plays its explicit move as a tap plays the best one (sheet §7). Any other drop is
  /// no move: the cards slide back, with the "can't" sound unless they went back to their pile.
  void _onDrop(CardDrop drop) {
    final state = _settle();
    final group = dragGroup(state, drop.pile, drop.index, drop.to);
    if (group == null && drop.to != drop.pile) {
      widget.sound.play(SoundEffect.cant);
    }
    _play(state, group ?? const [], drop.rects);
  }

  /// Plays [group] from [before]; cards [dropped] after a drag set off from where they lie.
  /// An empty group plays nothing and only brings those cards back.
  void _play(
    KlondikeState before,
    List<KlondikeMove> group, [
    Map<int, Rect> dropped = const {},
  ]) {
    // bestTarget, dragGroup and autoComplete give only legal moves: no group is refused.
    final steps = group.isEmpty ? [before] : _game.play(group)!;
    _sounds.play(before, group, steps, animate: _animate);
    _motion.play(before, steps, animate: _animate, dropped: dropped);
  }

  /// The cards of the undone group go back to their places in one step.
  void _undo() {
    if (_motion.isDealing) return;
    final before = _settle();
    if (!_game.undo()) return;
    _sounds.play(before, const [], [_game.state], animate: _animate);
    _motion.play(before, [_game.state], animate: _animate);
  }

  /// Deals the controller's game by hand, after the cards of [before] sweep off the table.
  void _deal(KlondikeState? before) {
    _sounds.deal(animate: _animate);
    _motion.deal(before, _game.state, animate: _animate);
  }

  void _pressSound() => widget.sound.play(SoundEffect.press);

  /// Saves [options] and uses them at once: a game not being played is dealt again; one being
  /// played asks first (it would count as lost), and keeps going if the player says no, the
  /// options waiting for the next deal. [menu] is the settings menu's context, closed before
  /// the question (one card at a time).
  Future<void> _applyOptions(
    KlondikeOptions options, {
    required BuildContext menu,
  }) async {
    final rules = _game.rules;
    if (widget.settings.optionsFor(rules).draw == options.draw) return;
    widget.settings.setOptions(rules, options);
    if (_game.started && _game.outcome == Outcome.playing) {
      SettingsButton.close(menu);
      final l10n = AppLocalizations.of(context);
      final now = await confirmOptionsNow(
        context,
        title: l10n.klondikeTitle,
        action: l10n.klondikeDealAgain,
        onPress: _pressSound,
      );
      if (!now || !mounted) return;
    }
    await _newGame(asked: true);
  }

  Future<void> _newGame({bool asked = false}) async {
    if (_motion.isDealing) return;
    final before = _settle();
    // Leaving a started game that isn't over abandons it (docs/ARCHITECTURE.md §6): ask first.
    if (!asked && _game.started && _game.outcome == Outcome.playing) {
      final l10n = AppLocalizations.of(context);
      final confirmed = await confirmAbandon(
        context,
        title: l10n.klondikeTitle,
        action: l10n.klondikeDealAgain,
        onPress: _pressSound,
      );
      if (!confirmed || !mounted) return;
    }
    _game.newGame();
    _deal(before);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = RetroColors.of(context);
    final f = TableFrame.of(context, deck: _deck);
    // Upright Home, settings and Statistics are square icon chips in the top bar; sideways all
    // five chips carry their labels in the rails, icons in one line (look.md §8.1).
    String? railLabel(String label) => f.sideways ? label : null;
    final home = RetroChipButton(
      semanticLabel: l10n.klondikeHome,
      label: railLabel(l10n.klondikeHome),
      alignStart: f.sideways,
      icon: const Icon(Icons.home_outlined),
      onPressed: _home,
    );
    final settings = SettingsButton(
      settings: widget.settings,
      gameRows: _settingsRows,
      alignRight: !f.sideways,
      label: railLabel(l10n.sessionSettings),
      alignStart: f.sideways,
    );
    final stats = RetroChipButton(
      semanticLabel: l10n.sessionStatistics,
      label: railLabel(l10n.sessionStatistics),
      alignStart: f.sideways,
      icon: const StatsIcon(),
      onPressed: () => unawaited(
        showStatsPanel(
          context,
          title: l10n.klondikeTitle,
          resetMessage: l10n.klondikeResetMessage,
          sections: _statsSections(l10n),
          read: () => _game.stats,
          reset: _game.clearStats,
          onPress: _pressSound,
        ),
      ),
    );
    final undo = RetroChipButton(
      semanticLabel: l10n.klondikeUndo,
      label: l10n.klondikeUndo,
      alignStart: f.sideways,
      icon: const Icon(Icons.undo),
      onPressed: _game.canUndo ? _undo : null,
    );
    final dealAgain = RetroChipButton(
      semanticLabel: l10n.klondikeDealAgain,
      label: l10n.klondikeDealAgain,
      alignStart: f.sideways,
      icon: const Icon(Icons.copy_outlined),
      onPressed: () => unawaited(_newGame()),
    );
    Widget hud() => KlondikeHud(
      // The count of the state on screen, so it counts up with a cascade.
      moves: l10n.klondikeMoves(_motion.to.moves),
      colors: colors,
    );

    return Listener(
      onPointerDown: (_) => _skip(),
      child: RetroPressSound(
        onPress: _pressSound,
        child: RetroSystemBars(
          child: DefaultTextStyle(
            style: const TextStyle(),
            child: CustomPaint(
              painter: BackgroundPainter.table(colors, top: f.topBar),
              child: ListenableBuilder(
                listenable: Listenable.merge([_motion, _win]),
                // The board follows the motion's frames and the cascade itself.
                child: KlondikeBoard(
                  motion: _motion,
                  cascade: _cascade,
                  onCardTap: _onCardTap,
                  onStockTap: _onStockTap,
                  onCardDrop: _onDrop,
                  deck: _deck,
                  top: f.boardTop,
                  bottom: f.boardBottom,
                  rail: f.rail,
                ),
                builder: (context, board) {
                  final won = _won;
                  // From the winning move on, while the finish still flies the cards home,
                  // so no menu or panel can be open when the win card rises.
                  final over = _game.outcome == Outcome.won;
                  // The table's Undo and Deal again fade out as the win card rises (§9).
                  final chips = won ? chipsLeft(_win.value) : 1.0;
                  Widget fading(Widget chip) => IgnorePointer(
                    ignoring: won,
                    child: Opacity(opacity: chips, child: chip),
                  );
                  final (undoChip, dealChip) = (
                    fading(undo),
                    fading(dealAgain),
                  );
                  return Stack(
                    fit: StackFit.expand,
                    children: [
                      Positioned(
                        top: f.top,
                        left: f.left,
                        right: f.right,
                        bottom: f.bottom,
                        child: board!,
                      ),
                      ...f.chipsAndTitle(
                        home: home,
                        // In sight but taking no taps once the game is won (see `over`).
                        settings: IgnorePointer(
                          ignoring: over,
                          child: settings,
                        ),
                        stats: IgnorePointer(ignoring: over, child: stats),
                        hud: hud(),
                        // The win card's own chips take over from these (look.md §9).
                        undo: chips > 0 ? undoChip : null,
                        dealAgain: chips > 0 ? dealChip : null,
                      ),
                      if (won && !_win.isDismissed)
                        Positioned.fill(
                          top: f.topBar,
                          // Room for the card's edge strip, which paints below its box.
                          bottom: f.bottom + RetroShape.edgeWinCard,
                          child: WinEntrance(
                            progress: _win.value,
                            top: f.winTop,
                            child: WinCard(
                              title: l10n.klondikeTitle,
                              headline: l10n.klondikeWon,
                              figures: [
                                WinFigure(
                                  number: clockText(l10n, _game.elapsedMs),
                                  label: l10n.klondikeWinTime,
                                ),
                                WinFigure(
                                  number: _game.state.moves.toString(),
                                  label: l10n.klondikeWinMoves,
                                ),
                              ],
                              againLabel: l10n.klondikeDealAgain,
                              onHome: _home,
                              onAgain: () => unawaited(_newGame()),
                            ),
                          ),
                        ),
                    ],
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// The statistics panel's blocks: one per draw mode (game sheet §2).
  List<StatsSection> _statsSections(AppLocalizations l10n) => [
    for (final (draw, heading) in [
      (DrawCount.one, l10n.klondikeStatsDraw1),
      (DrawCount.three, l10n.klondikeStatsDraw3),
    ])
      StatsSection(
        heading: heading,
        game: _game.rules.id,
        key: _game.rules.statsKey(KlondikeOptions(draw: draw)),
      ),
  ];

  /// Solitaire's own rows of the settings menu (look.md §8.6), above the app-wide ones: Draw, a
  /// rule that counts from the next deal (game sheet §2), and Deck, which applies at once.
  List<SettingsRow<Object?>> _settingsRows(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final settings = widget.settings;
    final rules = _game.rules;
    return [
      SettingsRow<DrawCount>(
        label: l10n.klondikeSettingDraw,
        value: settings.optionsFor(rules).draw,
        choices: [
          (
            value: DrawCount.one,
            label: l10n.klondikeDrawOne,
            semanticLabel: l10n.klondikeDrawOneCard,
          ),
          (
            value: DrawCount.three,
            label: l10n.klondikeDrawThree,
            semanticLabel: l10n.klondikeDrawThreeCards,
          ),
        ],
        onChanged: (draw) => unawaited(
          _applyOptions(KlondikeOptions(draw: draw), menu: context),
        ),
      ),
      SettingsRow<DeckSide>(
        label: l10n.klondikeSettingDeck,
        value: settings.prefsFor(klondikePrefs).deck,
        choices: [
          (
            value: DeckSide.left,
            label: l10n.klondikeDeckLeft,
            semanticLabel: l10n.klondikeDeckLeftLabel,
          ),
          (
            value: DeckSide.right,
            label: l10n.klondikeDeckRight,
            semanticLabel: l10n.klondikeDeckRightLabel,
          ),
        ],
        onChanged: (deck) =>
            settings.setPrefs(klondikePrefs, KlondikePrefs(deck: deck)),
      ),
    ];
  }

  /// Going home finishes a deal or a group at once (look.md §10.4), with no cascade.
  void _home() {
    _settle();
    _cascade.skip();
    unawaited(Navigator.maybePop(context));
  }
}
