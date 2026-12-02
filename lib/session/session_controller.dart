import 'dart:async';
import 'dart:math';

import 'package:flutter/widgets.dart';
import 'package:plainsimplegames_core/engine/rules.dart';
import 'package:plainsimplegames_core/engine/save_codec.dart';
import 'package:plainsimplegames_core/engine/session.dart';

import '../platform/storage.dart';

/// The one thing a game screen listens to (ARCHITECTURE.md §8): the current game as a core
/// [Session], and the toolbar's actions on it (New, Undo, Redo, Restart).
///
/// A controller from [load] keeps its game in `saves/<game id>.json` (§7): every change that
/// notifies listeners (below) is saved at once, the save of a won or lost game is deleted, and
/// hiding the app writes the game again if the last save failed. The constructor makes one that
/// keeps the game in memory only, as tests use it.
///
/// Listeners are called exactly when something a screen shows changed: after a group was played,
/// undone or redone, after a restart and after a new deal. A refused action changes nothing and
/// calls nobody, so a screen can rebuild on every call without comparing states first.
///
/// Like [Session], it never adds moves: the game's screen builds each group (the player's move
/// plus the auto-moves from the game's own pure functions) and passes it to [play]. Every new
/// game, the first one included, is dealt with the options `newOptions` gives at that moment
/// (by default [Rules.defaultOptions]), so a changed default counts from the next deal.
final class SessionController<O, D, S, M> extends ChangeNotifier {
  /// Deals the first game, kept in memory only: nothing is read or saved.
  ///
  /// [newSeed] gives the deal number of each new game; by default a random uint32. Tests pass
  /// fixed numbers so that every deal is known. [newOptions] gives the options of each new game;
  /// by default [Rules.defaultOptions].
  SessionController(
    Rules<O, D, S, M> rules, {
    int Function() newSeed = _randomSeed,
    O Function()? newOptions,
  }) : this._inMemory(rules, newSeed, newOptions ?? () => rules.defaultOptions);

  SessionController._inMemory(this.rules, this._newSeed, this._newOptions)
    : _session = _dealt(rules, _newOptions(), _newSeed()),
      _elapsedMs = 0,
      _storage = null;

  SessionController._saved(
    this.rules,
    this._newSeed,
    this._newOptions,
    this._session,
    this._elapsedMs,
    AppStorage this._storage,
  ) {
    _lifecycle = AppLifecycleListener(onHide: _saveIfChanged);
  }

  /// Resumes the game of [rules] saved in [storage], or deals a new one and saves it at once.
  ///
  /// A save that is missing, broken or of a won or lost game gives a new deal: a broken file
  /// counts as no file (§7), and a finished game's result was recorded when it ended (§6), so
  /// its save is only dropped, here by the new game's save written over it. A new game is
  /// saved before its first move because the app can be killed without notice: unsaved, the
  /// next open would deal different cards. A resumed game has nothing to redo, and undo works.
  /// [newSeed] and [newOptions] are as for the constructor.
  static Future<SessionController<O, D, S, M>> load<O, D, S, M>(
    Rules<O, D, S, M> rules,
    AppStorage storage, {
    int Function() newSeed = _randomSeed,
    O Function()? newOptions,
  }) async {
    final options = newOptions ?? () => rules.defaultOptions;
    final json = await storage.readJson(_saveName(rules.id));
    final saved = SaveCodec(rules).decode(json);
    if (saved != null &&
        rules.outcome(saved.session.state) == Outcome.playing) {
      return SessionController._saved(
        rules,
        newSeed,
        options,
        saved.session,
        saved.elapsedMs,
        storage,
      );
    }
    return SessionController._saved(
      rules,
      newSeed,
      options,
      _dealt(rules, options(), newSeed()),
      0,
      storage,
    ).._save();
  }

  final Rules<O, D, S, M> rules;

  final int Function() _newSeed;

  final O Function() _newOptions;

  Session<O, D, S, M> _session;

  /// The play time of this game as saved. There is no clock yet: it is carried from the save
  /// it was loaded from to the saves written, and a new game starts at 0.
  int _elapsedMs;

  /// Where the game is saved; null for a game kept in memory only.
  final AppStorage? _storage;

  AppLifecycleListener? _lifecycle;

  /// Counts the changes to the game, so that hiding the app can tell whether the file is
  /// behind.
  int _revision = 0;

  /// The [_revision] the newest save was requested for, or -1 once that save failed. A loaded
  /// game is what its file holds, so both start equal.
  int _savedRevision = 0;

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
    if (steps != null) _changed();
    return steps;
  }

  /// Takes back the last group, auto-moves included. Returns whether it did.
  bool undo() => _changedIf(_session.undo());

  /// Plays the last undone group again. Returns whether there was one.
  bool redo() => _changedIf(_session.redo());

  /// Goes back to the start of the same deal; [started] stays true. Returns false, and changes
  /// nothing, unless [canRestart].
  bool restart() => canRestart && _changedIf(_session.restart());

  /// Deals a new game with a new deal number. Always allowed: asking before abandoning a started
  /// game is the screen's part (see [started]).
  void newGame() {
    _session = _dealt(rules, _newOptions(), _newSeed());
    _elapsedMs = 0;
    _changed();
  }

  @override
  void dispose() {
    _lifecycle?.dispose();
    super.dispose();
  }

  bool _changedIf(bool changed) {
    if (changed) _changed();
    return changed;
  }

  /// Saves before notifying, so a listener that throws cannot cost the player the move.
  void _changed() {
    _revision++;
    _save();
    notifyListeners();
  }

  /// Force-stop and low-memory kills give no callback at all, which is why every change saves
  /// at once. Hiding is the last chance to fix a save that failed.
  void _saveIfChanged() {
    if (_savedRevision != _revision) _save();
  }

  /// Queues the save of the game as it is now, or the deletion of its file once it is won or
  /// lost: a finished game takes no move, and a save of it would only be dropped (§6).
  void _save() {
    final storage = _storage;
    if (storage == null) return;
    final revision = _savedRevision = _revision;
    final name = _saveName(rules.id);
    final done = outcome == Outcome.playing
        ? storage.writeJson(
            name,
            SaveCodec(rules).encode(_session, elapsedMs: _elapsedMs),
          )
        : storage.delete(name);
    unawaited(_reportFailure(done, revision));
  }

  /// A save runs after the action that asked for it has returned, so a failure cannot reach the
  /// screen as an exception; it goes to Flutter's error reporting instead, like other errors
  /// nobody can catch. Errors (bugs) are not caught here and stay uncaught.
  Future<void> _reportFailure(Future<void> save, int revision) async {
    try {
      await save;
    } on Exception catch (exception, stack) {
      // Unless a newer save is on its way, the file is behind the game now.
      if (_savedRevision == revision) _savedRevision = -1;
      FlutterError.reportError(
        FlutterErrorDetails(
          exception: exception,
          stack: stack,
          library: 'session',
          context: ErrorDescription('while saving the ${rules.id} game'),
        ),
      );
    }
  }
}

String _saveName(String gameId) => 'saves/$gameId.json';

Session<O, D, S, M> _dealt<O, D, S, M>(
  Rules<O, D, S, M> rules,
  O options,
  int seed,
) {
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
