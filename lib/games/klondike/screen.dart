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
import '../../session/session_controller.dart';
import '../../session/settings.dart';
import '../../session/sound_effects.dart';
import 'abandon_dialog.dart';
import 'board.dart';
import 'cascade.dart';
import 'frame.dart';
import 'hud.dart';
import 'input.dart';
import 'motion.dart';
import 'settings_menu.dart';
import 'sounds.dart';
import 'win_card.dart';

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
/// It only listens to [controller] (ARCHITECTURE.md §8), which `SessionHost` owns. Its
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

  /// Once the last card has arrived, not while the finish still sends cards home.
  bool get _won => _game.outcome == Outcome.won && !_motion.isMoving;

  /// ARCHITECTURE.md §9: no animation when the system asks for reduced motion.
  bool get _animate => !MediaQuery.disableAnimationsOf(context);

  @override
  void initState() {
    super.initState();
    _game.addListener(_onGameChanged);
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
          ? _cascade.start(context, _game.state, _game.seed)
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

  void _play(KlondikeState before, List<KlondikeMove> group) {
    // bestTarget and autoComplete give only legal moves, so the group is never refused.
    final steps = _game.play(group)!;
    _sounds.play(before, group, steps, animate: _animate);
    _motion.play(before, steps, animate: _animate);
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

  Future<void> _newGame() async {
    if (_motion.isDealing) return;
    final before = _settle();
    // Leaving a started game that isn't over abandons it (ARCHITECTURE.md §6): ask first.
    if (_game.started && _game.outcome == Outcome.playing) {
      final confirmed = await confirmAbandon(context);
      if (!confirmed || !mounted) return;
    }
    _game.newGame();
    _deal(before);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = RetroColors.of(context);
    final f = TableFrame.of(context);
    final home = RetroChipButton(
      semanticLabel: l10n.klondikeHome,
      icon: const Icon(Icons.home_outlined),
      onPressed: _home,
    );
    final settings = SettingsButton(
      settings: widget.settings,
      rules: _game.rules,
      alignRight: !f.sideways,
    );
    final undo = RetroChipButton(
      semanticLabel: l10n.klondikeUndo,
      label: l10n.klondikeUndo,
      icon: const Icon(Icons.undo),
      onPressed: _game.canUndo ? _undo : null,
    );
    final dealAgain = RetroChipButton(
      semanticLabel: l10n.klondikeDealAgain,
      label: l10n.klondikeDealAgain,
      icon: const Icon(Icons.copy_outlined),
      onPressed: () => unawaited(_newGame()),
    );
    Widget hud() => KlondikeHud(
      // The count of the state on screen, so it counts up with a cascade.
      moves: l10n.klondikeMoves(_motion.to.moves),
      colors: colors,
    );
    const chipGap = TableFrame.chipGap, inset = TableFrame.homeInset;

    return Listener(
      onPointerDown: (_) => _skip(),
      child: RetroPressSound(
        onPress: () => widget.sound.play(SoundEffect.press),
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
                  top: f.boardTop,
                  bottom: f.boardBottom,
                ),
                builder: (context, board) {
                  final won = _won;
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
                      // Sideways the chips and the title lie in the gutters beside the columns.
                      if (f.gutter case (:final left, :final right)) ...[
                        f.inGutter(
                          left,
                          true,
                          Alignment.topLeft,
                          Row(
                            children: [
                              home,
                              const SizedBox(width: chipGap),
                              settings,
                            ],
                          ),
                        ),
                        f.inGutter(right, true, Alignment.topCenter, hud()),
                        // The win card's own chips take over from these (look.md §9).
                        if (chips > 0) ...[
                          f.inGutter(
                            left,
                            false,
                            Alignment.bottomLeft,
                            undoChip,
                          ),
                          f.inGutter(
                            right,
                            false,
                            Alignment.bottomRight,
                            dealChip,
                          ),
                        ],
                      ] else ...[
                        // Between the Home and settings chips, so large text shrinks the title
                        // rather than running it under a chip.
                        Positioned(
                          top: f.hudTop,
                          left: f.left + inset + TableFrame.chip + chipGap,
                          right: f.right + inset + TableFrame.chip + chipGap,
                          child: TableFrame.fitted(Alignment.topCenter, hud()),
                        ),
                        Positioned(
                          top: f.chipTop,
                          left: f.left + inset,
                          child: home,
                        ),
                        Positioned(
                          top: f.chipTop,
                          right: f.right + inset,
                          child: settings,
                        ),
                        if (chips > 0) ...[
                          // Each chip keeps to its half, so large text shrinks the labels rather
                          // than running one chip into the other.
                          Positioned(
                            left: f.left + TableFrame.bottomInset,
                            width: f.halfWidth,
                            bottom: f.chipsBottom,
                            child: TableFrame.fitted(
                              Alignment.bottomLeft,
                              undoChip,
                            ),
                          ),
                          Positioned(
                            right: f.right + TableFrame.bottomInset,
                            width: f.halfWidth,
                            bottom: f.chipsBottom,
                            child: TableFrame.fitted(
                              Alignment.bottomRight,
                              dealChip,
                            ),
                          ),
                        ],
                      ],
                      if (won && !_win.isDismissed)
                        Positioned.fill(
                          top: f.topBar,
                          // Room for the card's edge strip, which paints below its box.
                          bottom: f.bottom + RetroShape.edgeWinCard,
                          child: WinEntrance(
                            progress: _win.value,
                            top: f.winTop,
                            child: WinCard(
                              moves: _game.state.moves,
                              timeMs: _game.elapsedMs,
                              onHome: _home,
                              onDealAgain: () => unawaited(_newGame()),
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

  /// Going home finishes a deal or a group at once (look.md §10.4), with no cascade.
  void _home() {
    _settle();
    _cascade.skip();
    unawaited(Navigator.maybePop(context));
  }
}
