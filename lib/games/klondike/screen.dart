import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:plainsimplegames_core/engine/rules.dart';
import 'package:plainsimplegames_core/games/klondike/deal.dart';
import 'package:plainsimplegames_core/games/klondike/move.dart';
import 'package:plainsimplegames_core/games/klondike/options.dart';
import 'package:plainsimplegames_core/games/klondike/state.dart';

import '../../l10n/app_localizations.dart';
import '../../retro/background.dart';
import '../../retro/chip_button.dart';
import '../../retro/colors.dart';
import '../../retro/shape.dart';
import '../../retro/system_bars.dart';
import '../../session/session_controller.dart';
import 'abandon_dialog.dart';
import 'board.dart';
import 'hud.dart';
import 'input.dart';
import 'layout.dart';
import 'motion.dart';
import 'win_card.dart';

typedef KlondikeController =
    SessionController<
      KlondikeOptions,
      KlondikeDeal,
      KlondikeState,
      KlondikeMove
    >;

/// The Solitaire screen of docs/look.md §8 (rules: docs/games/klondike.md §7–§10): the printed
/// table, the title and move count, the chips lying on it (Home, Undo, Deal again; no Redo or
/// Restart, C12) and the win card once the game is won.
///
/// It only listens to [controller] (ARCHITECTURE.md §8), which `SessionHost` owns. Its
/// constructor fits `GameEntry`'s screen function: `KlondikeScreen.new`.
class KlondikeScreen extends StatefulWidget {
  const KlondikeScreen(this.controller, {super.key});

  final KlondikeController controller;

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

  KlondikeController get _game => widget.controller;

  /// Once the last card has arrived, not while the finish still sends cards home. The rise
  /// 1.6 s into the cascade (look.md §9) comes with the cascade.
  bool get _won => _game.outcome == Outcome.won && !_motion.isMoving;

  /// ARCHITECTURE.md §9: no animation when the system asks for reduced motion.
  bool get _animate => !MediaQuery.disableAnimationsOf(context);

  @override
  void initState() {
    super.initState();
    _game.addListener(_onGameChanged);
    _motion.addListener(_onMotion);
  }

  /// A fresh game is dealt by hand when its screen opens (look.md §10.4); a started one shows
  /// its board at once. Here rather than in [initState], which can't ask for reduced motion.
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_opened) return;
    _opened = true;
    if (!_game.started) _motion.deal(null, _game.state, animate: _animate);
  }

  bool _opened = false;

  @override
  void dispose() {
    _game.removeListener(_onGameChanged);
    _motion.dispose();
    _win.dispose();
    super.dispose();
  }

  /// The win card rises once the game is won and its cards have arrived; a new game hides it.
  void _onMotion() {
    if (!_won) {
      if (!_win.isDismissed) _win.value = 0;
    } else if (_win.isDismissed) {
      _animate ? unawaited(_win.forward()) : _win.value = 1;
    }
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
    _motion.play(before, steps, animate: _animate);
  }

  /// The cards of the undone group go back to their places in one step.
  void _undo() {
    if (_motion.isDealing) return;
    final before = _settle();
    if (_game.undo()) _motion.play(before, [_game.state], animate: _animate);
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
    _motion.deal(before, _game.state, animate: _animate);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = RetroColors.of(context);
    final screen = MediaQuery.sizeOf(context);
    final padding = MediaQuery.paddingOf(context);
    final gestures = MediaQuery.systemGestureInsetsOf(context);
    // The system's gesture zones stay free (ARCHITECTURE.md §8), and so do a display cutout
    // and the system bars. Both are measured from the screen's edge, so the larger one counts.
    final left = math.max(gestures.left, padding.left);
    final right = math.max(gestures.right, padding.right);
    final top = math.max(gestures.top, padding.top);
    final bottom = math.max(gestures.bottom, padding.bottom);
    final area = Size(
      screen.width - left - right,
      screen.height - top - bottom,
    );

    final home = RetroChipButton(
      semanticLabel: l10n.klondikeHome,
      icon: const Icon(Icons.home_outlined),
      onPressed: _home,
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

    // Upright: the top bar is 78 pt with the status bar in it (look.md §8.1); a taller status
    // bar pushes it down so the Home chip stays clear, and large text so the title clears the
    // cards. The bottom chips sit 30 pt up, or clear of a taller system inset.
    final topBarBase = math.max(_topBar, top + _chipGap + _chip);
    final hudTop = topBarBase - _hudTop;
    final uprightTop = math.max(
      topBarBase,
      hudTop +
          KlondikeHud.heightFor(MediaQuery.textScalerOf(context)) +
          _chipGap,
    );
    final chipsBottom = math.max(_bottomGap, bottom);
    // The board is the area between the insets; upright it keeps its top for the title bar and
    // its bottom for the chips, as far up from its own bottom as the sheet's 86 pt allow.
    final boardTop = uprightTop - top;
    final boardBottom = bottomReserve - _bottomGap + chipsBottom - bottom;
    // The layout picks the way that gives the bigger cards; sideways it has gutters.
    final gutter = gutters(area, top: boardTop, bottom: boardBottom);
    final sideways = gutter != null;
    final topBar = sideways ? top : uprightTop;
    final half = area.width / 2 - _bottomInset - _chipGap / 2;
    // The win card's top: 190 pt down the sheet's 766 pt board (§9), scaled with the board.
    final winTop = 190 / 766 * (screen.height - topBar - bottom);

    // Sideways the chips and the title lie in the gutters beside the columns, each in a half.
    final origin = Offset(left, top);
    Widget inGutter(Rect strip, bool top, Alignment align, Widget child) {
      final half = Rect.fromLTRB(
        strip.left,
        top ? strip.top : strip.center.dy,
        strip.right,
        top ? strip.center.dy : strip.bottom,
      ).shift(origin).deflate(_gutterPad);
      return Positioned.fromRect(
        rect: half,
        child: Align(
          alignment: align,
          child: FittedBox(fit: BoxFit.scaleDown, child: child),
        ),
      );
    }

    return RetroSystemBars(
      child: DefaultTextStyle(
        style: const TextStyle(),
        child: CustomPaint(
          painter: BackgroundPainter.table(colors, top: topBar),
          child: ListenableBuilder(
            listenable: Listenable.merge([_motion, _win]),
            // The board follows the motion's frames itself.
            child: KlondikeBoard(
              motion: _motion,
              onCardTap: _onCardTap,
              onStockTap: _onStockTap,
              top: boardTop,
              bottom: boardBottom,
            ),
            builder: (context, board) {
              final won = _won;
              // The table's Undo and Deal again fade out as the win card rises (§9).
              final chips = won ? chipsLeft(_win.value) : 1.0;
              Widget fading(Widget chip) => IgnorePointer(
                ignoring: won,
                child: Opacity(opacity: chips, child: chip),
              );
              final (undoChip, dealChip) = (fading(undo), fading(dealAgain));
              return Stack(
                fit: StackFit.expand,
                children: [
                  Positioned(
                    top: top,
                    left: left,
                    right: right,
                    bottom: bottom,
                    child: board!,
                  ),
                  if (gutter case (:final left, :final right)) ...[
                    inGutter(left, true, Alignment.topLeft, home),
                    inGutter(right, true, Alignment.topCenter, hud()),
                    // The win card's own chips take over from these (look.md §9).
                    if (chips > 0) ...[
                      inGutter(left, false, Alignment.bottomLeft, undoChip),
                      inGutter(right, false, Alignment.bottomRight, dealChip),
                    ],
                  ] else ...[
                    // Between the Home chip and the same margin on the right, so large text
                    // shrinks the title rather than running it under the chip.
                    Positioned(
                      top: hudTop,
                      left: left + _homeInset + _chip + _chipGap,
                      right: right + _homeInset + _chip + _chipGap,
                      child: Align(
                        alignment: Alignment.topCenter,
                        child: FittedBox(fit: BoxFit.scaleDown, child: hud()),
                      ),
                    ),
                    Positioned(
                      top: topBarBase - _chipGap - _chip,
                      left: left + _homeInset,
                      child: home,
                    ),
                    if (chips > 0) ...[
                      // Each chip keeps to its half, so large text shrinks the labels rather
                      // than running one chip into the other.
                      Positioned(
                        left: left + _bottomInset,
                        width: half,
                        bottom: chipsBottom,
                        child: Align(
                          alignment: Alignment.bottomLeft,
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: undoChip,
                          ),
                        ),
                      ),
                      Positioned(
                        right: right + _bottomInset,
                        width: half,
                        bottom: chipsBottom,
                        child: Align(
                          alignment: Alignment.bottomRight,
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: dealChip,
                          ),
                        ),
                      ),
                    ],
                  ],
                  if (won)
                    Positioned.fill(
                      top: topBar,
                      // Room for the card's edge strip, which paints below its box.
                      bottom: bottom + RetroShape.edgeWinCard,
                      child: CustomSingleChildLayout(
                        delegate: WinCardPlace(winTop),
                        child: WinEntrance(
                          progress: _win.value,
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: WinCard(
                              moves: _game.state.moves,
                              onHome: _home,
                              onDealAgain: () => unawaited(_newGame()),
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  /// Going home finishes a deal or a group at once (look.md §10.4).
  void _home() {
    _settle();
    unawaited(Navigator.maybePop(context));
  }

  // Positions of look.md §8.1, in points.
  static const _topBar = BackgroundPainter.topBar;
  static const _chip = RetroShape.minTouchTarget;
  static const _chipGap = 8.0;
  static const _homeInset = 14.0;
  static const _bottomInset = 18.0;
  static const _bottomGap = 30.0;

  /// The title's top above the end of the top bar, as in the mockup: the title and count sit
  /// a little lower than the Home chip's middle.
  static const _hudTop = 44.0;

  /// Sideways: how far chips and title keep from the edges of their gutter half, room for a
  /// chip's edge strip and shadow too.
  static const _gutterPad = 12.0;
}
