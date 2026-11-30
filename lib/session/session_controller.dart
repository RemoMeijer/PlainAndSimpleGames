import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:plainsimplegames_core/engine/rules.dart';
import 'package:plainsimplegames_core/engine/session.dart';

/// The one thing a game screen listens to (ARCHITECTURE.md §8): the current game as a core
/// [Session], and the toolbar's actions on it (New, Undo, Redo, Restart).
///
/// Listeners are called exactly when something a screen shows changed: after a group was played,
/// undone or redone, after a restart and after a new deal. A refused action changes nothing and
/// calls nobody, so a screen can rebuild on every call without comparing states first.
///
/// Like [Session], it never adds moves: the game's screen builds each group (the player's move
/// plus the auto-moves from the game's own pure functions) and passes it to [play]. Every new
/// game, the first one included, uses [Rules.defaultOptions]: the player has no way to pick
/// others yet.
final class SessionController<O, D, S, M> extends ChangeNotifier {
  /// Deals the first game.
  ///
  /// [newSeed] gives the deal number of each new game; by default a random uint32. Tests pass
  /// fixed numbers so that every deal is known.
  SessionController(this.rules, {int Function() newSeed = _randomSeed})
    : _newSeed = newSeed,
      _session = _dealt(rules, newSeed());

  final Rules<O, D, S, M> rules;

  final int Function() _newSeed;

  Session<O, D, S, M> _session;

  /// The board as it stands now: what the screen draws once any step animation is over.
  S get state => _session.state;

  /// The number the deal was made from, which the game can show as its deal number.
  int get seed => _session.seed;

  /// Whether a group was ever played in this game; undo and restart keep it (§6). While it is
  /// true and [outcome] is still [Outcome.playing], a new game abandons this one, so the screen
  /// asks the player first.
  bool get started => _session.started;

  /// Whether the game is still being played or was won or lost. A finished game takes no move,
  /// undo or restart (§6); only [newGame] leaves it.
  Outcome get outcome => rules.outcome(_session.state);

  bool get canUndo => _session.canUndo;

  bool get canRedo => _session.canRedo;

  /// Whether [restart] would change the board: there is a group to take back, which is never so
  /// once the game is finished. On a board already at its start, [Session.restart] would only
  /// drop the groups left to redo, which nobody presses Restart for.
  bool get canRestart => canUndo;

  /// Plays [group] as one unit (see [Session.play]) and returns the state after each of its
  /// moves, so the screen can animate the steps; [state] is already the last of them. Returns
  /// null, changes nothing and notifies nobody when the group is empty or any move is refused.
  List<S>? play(List<M> group) {
    final steps = _session.play(group);
    if (steps != null) notifyListeners();
    return steps;
  }

  /// Takes back the last group, auto-moves included. Returns whether it did.
  bool undo() => _notifiedIf(_session.undo());

  /// Plays the last undone group again. Returns whether there was one.
  bool redo() => _notifiedIf(_session.redo());

  /// Goes back to the start of the same deal; [started] stays true. Returns false, and changes
  /// nothing, unless [canRestart].
  bool restart() => canRestart && _notifiedIf(_session.restart());

  /// Deals a new game with a new deal number. Always allowed: asking before abandoning a started
  /// game is the screen's part (see [started]).
  void newGame() {
    _session = _dealt(rules, _newSeed());
    notifyListeners();
  }

  bool _notifiedIf(bool changed) {
    if (changed) notifyListeners();
    return changed;
  }
}

Session<O, D, S, M> _dealt<O, D, S, M>(Rules<O, D, S, M> rules, int seed) {
  final options = rules.defaultOptions;
  return Session(
    rules: rules,
    options: options,
    seed: seed,
    deal: rules.deal(options, seed),
  );
}

/// Deal numbers are uint32: the engine's `Rng` ignores higher bits.
const _seedCount = 1 << 32;

/// `dart:math`'s [Random] is banned from core because its output may change between SDK
/// releases, which would change what a deal number means. Picking the number is different: it
/// only has to be unpredictable, never reproducible. The engine's `Rng` turns it into the same
/// deal everywhere, and a save keeps the deal itself.
final _random = Random();

int _randomSeed() => _random.nextInt(_seedCount);
