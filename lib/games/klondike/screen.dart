import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:plainsimplegames_core/engine/rules.dart';
import 'package:plainsimplegames_core/games/klondike/deal.dart';
import 'package:plainsimplegames_core/games/klondike/move.dart';
import 'package:plainsimplegames_core/games/klondike/options.dart';
import 'package:plainsimplegames_core/games/klondike/state.dart';

import '../../l10n/app_localizations.dart';
import '../../session/session_controller.dart';
import 'board.dart';
import 'input.dart';
import 'motion.dart';

typedef KlondikeController =
    SessionController<
      KlondikeOptions,
      KlondikeDeal,
      KlondikeState,
      KlondikeMove
    >;

/// The Solitaire screen (docs/games/klondike.md §7–§10): the table, the toolbar (New, Undo,
/// Redo, Restart; C12), the move count and a message when the game is won.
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

  KlondikeController get _game => widget.controller;

  /// ARCHITECTURE.md §9: no animation when the system asks for reduced motion.
  bool get _animate => !MediaQuery.disableAnimationsOf(context);

  @override
  void initState() {
    super.initState();
    _game.addListener(_onGameChanged);
  }

  @override
  void dispose() {
    _game.removeListener(_onGameChanged);
    _motion.dispose();
    super.dispose();
  }

  /// Every change of the game is shown at once and the toolbar updated. When the change came
  /// from this screen and has steps to animate, the action starts them right afterwards, before
  /// the next frame, so the jump is never seen.
  void _onGameChanged() {
    _motion.show(_game.state);
    setState(() {});
  }

  /// Ends a step cascade that may still be playing by showing the controller's state, and
  /// returns that state: every input is handled on the board the controller holds, never on
  /// one half-way through an animation.
  KlondikeState _settle() {
    _motion.show(_game.state);
    return _game.state;
  }

  void _onCardTap(int card) {
    final state = _settle();
    final at = locate(state, card);
    // The cascade may have carried the card to a place where it takes no tap.
    if (at == null || !isTappable(state, at.pile, at.index)) return;
    final group = tapGroup(state, at.pile, at.index);
    if (group != null) {
      _play(state, group);
    } else if (_animate) {
      // Nothing legal: the card and those on it shake (the "can't" sound comes later).
      _motion.shake({...state.piles[at.pile].skip(at.index)});
    }
  }

  void _onStockTap() {
    final state = _settle();
    // Null only when the stock and the waste are both empty, or when the cascade the tap cut
    // short won the game: nothing to shake either way.
    if (tapGroup(state, stockPile, 0) case final group?) _play(state, group);
  }

  void _play(KlondikeState before, List<KlondikeMove> group) {
    // bestTarget and autoMoves give only legal moves, so the group is never refused.
    final steps = _game.play(group)!;
    _motion.play(before, steps, animate: _animate);
  }

  /// Undo, redo or restart: the cards go to their new places in one step.
  void _jump(bool Function() action) {
    final before = _settle();
    if (action()) _motion.play(before, [_game.state], animate: _animate);
  }

  Future<void> _newGame() async {
    _settle();
    // Leaving a started game that isn't over abandons it (ARCHITECTURE.md §6): ask first.
    if (_game.started && _game.outcome == Outcome.playing) {
      final confirmed = await _confirmAbandon();
      if (!confirmed || !mounted) return;
    }
    // A new deal is shown at once: its cards have no old places worth animating from.
    _game.newGame();
  }

  Future<bool> _confirmAbandon() async {
    final l10n = AppLocalizations.of(context);
    final cancel = MaterialLocalizations.of(context).cancelButtonLabel;
    final answer = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.klondikeAbandonTitle),
        content: Text(l10n.klondikeAbandonMessage),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(cancel),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(l10n.klondikeNewGame),
          ),
        ],
      ),
    );
    return answer ?? false;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.klondikeTitle),
        actions: [
          Padding(
            padding: const EdgeInsetsDirectional.only(end: 16),
            child: Center(
              child: ListenableBuilder(
                listenable: _motion,
                // The count of the state on screen, so it counts up with a cascade.
                builder: (context, _) =>
                    Text(l10n.klondikeMoves(_motion.to.moves)),
              ),
            ),
          ),
        ],
      ),
      body: Stack(
        fit: StackFit.expand,
        children: [
          KlondikeBoard(
            motion: _motion,
            onCardTap: _onCardTap,
            onStockTap: _onStockTap,
          ),
          ListenableBuilder(
            listenable: _motion,
            // Once the last card has arrived, not while the winning cascade still plays.
            builder: (context, _) =>
                _game.outcome == Outcome.won && !_motion.isMoving
                ? _WinMessage(onNewGame: () => unawaited(_newGame()))
                : const SizedBox.shrink(),
          ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        top: false,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: [
            IconButton(
              tooltip: l10n.klondikeNewGame,
              icon: const Icon(Icons.add),
              onPressed: () => unawaited(_newGame()),
            ),
            IconButton(
              tooltip: l10n.klondikeUndo,
              icon: const Icon(Icons.undo),
              onPressed: _game.canUndo ? () => _jump(_game.undo) : null,
            ),
            IconButton(
              tooltip: l10n.klondikeRedo,
              icon: const Icon(Icons.redo),
              onPressed: _game.canRedo ? () => _jump(_game.redo) : null,
            ),
            IconButton(
              tooltip: l10n.klondikeRestart,
              icon: const Icon(Icons.replay),
              onPressed: _game.canRestart ? () => _jump(_game.restart) : null,
            ),
          ],
        ),
      ),
    );
  }
}

/// A plain win message; the celebration comes later (docs/games/klondike.md §10).
class _WinMessage extends StatelessWidget {
  const _WinMessage({required this.onNewGame});

  final VoidCallback onNewGame;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return Center(
      child: Material(
        elevation: 6,
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(l10n.klondikeWon, style: theme.textTheme.headlineSmall),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: onNewGame,
                child: Text(l10n.klondikeNewGame),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
