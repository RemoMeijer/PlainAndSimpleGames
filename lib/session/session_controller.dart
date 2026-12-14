import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:plainsimplegames_core/engine/clock.dart';
import 'package:plainsimplegames_core/engine/deals_on_first_move.dart';
import 'package:plainsimplegames_core/engine/rng.dart';
import 'package:plainsimplegames_core/engine/rules.dart';
import 'package:plainsimplegames_core/engine/save_codec.dart';
import 'package:plainsimplegames_core/engine/session.dart';
import 'package:plainsimplegames_core/engine/stats.dart';

import '../platform/storage.dart';
import 'isolate_job.dart';
import 'opponent.dart';
import 'stats.dart';

/// The one thing a game screen listens to (docs/ARCHITECTURE.md §8): the current game as a core
/// [Session], and the toolbar's actions on it (New, Undo).
///
/// A controller from [load] keeps its game in `saves/<game id>.json` (§7): every change that
/// notifies listeners (below) is saved at once, a finished game (won, lost or drawn) included,
/// and hiding the app writes the game again if the last save failed. The constructor makes one
/// that keeps the game in memory only, as tests use it.
///
/// Listeners are called exactly when something a screen shows changed: after a group was played
/// or undone, and after a new deal. A refused action changes nothing and
/// calls nobody, so a screen can rebuild on every call without comparing states first.
///
/// Like [Session], it never adds moves: the game's screen builds each group (the player's move
/// plus the auto-moves from the game's own pure functions) and passes it to [play]. Every new
/// game, the first one included, is dealt with the options `newOptions` gives at that moment
/// (by default [Rules.defaultOptions]), so a changed default counts from the next deal.
///
/// It keeps the game's play time ([elapsedMs]), which runs only while the game is Playing
/// (started, not yet finished) and on screen (§6): from the first move until the game ends, the
/// app is hidden or the controller is disposed, as its screen goes. And it records each game
/// in [StatsController] once, when it ends: won, lost or drawn by a move, or abandoned by
/// [newGame]. A game whose stats key is null (see [Rules.statsKey]) is never recorded.
///
/// A game whose rules implement [DealsOnFirstMove] (§4) starts fresh on the empty deal. Its first
/// group makes the real deal off the UI thread (see [generating]), then becomes a new game of the
/// same options and seed with that group played first. Other games never wait.
///
/// A game against the computer has an [Opponent]. Whenever the game is being played and it is
/// the computer's turn (after a player's group, or on load), the controller finds the computer's
/// move off the UI thread (see [thinking]) and plays it as a group of its own, saved and
/// notified like any other. [undo] takes back to the player's turn.
///
/// A result is recorded only once the save that ends the game has landed: the finished game's
/// save, or for an abandoned one the new deal's. So when the stats hold a result, the save no
/// longer holds that game as playing, and a kill can never give the game back to be counted
/// again. A kill between the two writes, or a save that fails, loses that one result instead.
final class SessionController<O, D, S, M> extends ChangeNotifier {
  /// Deals the first game, kept in memory only: nothing is read or saved.
  ///
  /// [newSeed] gives the deal number of each new game, from its options and the deal number of
  /// the game before it (null for the first one, or when there is none to know); by default a
  /// random uint32. A game may pick only some numbers (Klondike: winnable deals), and walk on
  /// from the previous one so that no deal comes again soon. Tests pass fixed numbers so that
  /// every deal is known. [newOptions] gives the options of each new game;
  /// by default [Rules.defaultOptions]. [stats] records each game as it ends; null records
  /// nothing. [nowMs] gives monotonic milliseconds for the clock; by default the time since the
  /// app first asked. [withoutCheck] gives, for a game that deals on its first move, the
  /// options of a quick deal for [playWithoutCheck] (Minesweeper: no-guess off); null offers none.
  /// [opponent] is the computer the player plays against; null for a game without one.
  SessionController(
    Rules<O, D, S, M> rules, {
    int Function(O options, int? previous) newSeed = randomSeed,
    O Function()? newOptions,
    StatsController? stats,
    int Function() nowMs = _monotonicMs,
    O Function(O options)? withoutCheck,
    Opponent<O, D, S, M>? opponent,
  }) : this._(
         rules,
         newSeed,
         newOptions ?? () => rules.defaultOptions,
         stats,
         nowMs,
         withoutCheck,
         opponent,
         null,
         null,
         0,
         null,
       );

  SessionController._(
    this.rules,
    this._newSeed,
    this._newOptions,
    this._stats,
    this._nowMs,
    this._withoutCheck,
    this._opponent,
    this._storage,
    Session<O, D, S, M>? session,
    int elapsedMs,
    int? previousSeed,
  ) : _session =
          session ?? _dealt(rules, _newOptions(), _newSeed, previousSeed),
      _clock = Clock(elapsedMs),
      _savedElapsedMs = elapsedMs {
    _lifecycle = AppLifecycleListener(onHide: _hide, onShow: _show);
    _runClock();
    // A game saved while the computer was thinking resumes with it to move (chess.md §10).
    _thinkIfItsTurn();
  }

  /// Resumes the game of [rules] saved in [storage], or deals a new one and saves it at once.
  ///
  /// A save that is missing, broken or of a finished game gives a new deal: a broken file
  /// counts as no file (§7), and a finished game's result was recorded when it ended (§6), so
  /// its save is only dropped, here by the new game's save written over it, and nothing is
  /// recorded again. A save that is there but cannot be read throws, as [AppStorage.readJson]
  /// does: it may hold a game in progress, so no new deal is written over it. A new game is
  /// saved before its first move because the app can be killed without notice: unsaved, the
  /// next open would deal different cards. A resumed game can be undone.
  /// The other parameters are as for the constructor.
  static Future<SessionController<O, D, S, M>> load<O, D, S, M>(
    Rules<O, D, S, M> rules,
    AppStorage storage, {
    int Function(O options, int? previous) newSeed = randomSeed,
    O Function()? newOptions,
    StatsController? stats,
    int Function() nowMs = _monotonicMs,
    O Function(O options)? withoutCheck,
    Opponent<O, D, S, M>? opponent,
  }) async {
    final options = newOptions ?? () => rules.defaultOptions;
    final json = await storage.readJson(_saveName(rules.id));
    final saved = SaveCodec(rules).decode(json);
    if (saved != null &&
        rules.outcome(saved.session.state) == Outcome.playing) {
      return SessionController._(
        rules,
        newSeed,
        options,
        stats,
        nowMs,
        withoutCheck,
        opponent,
        storage,
        saved.session,
        saved.elapsedMs,
        null,
      );
    }
    final controller = SessionController._(
      rules,
      newSeed,
      options,
      stats,
      nowMs,
      withoutCheck,
      opponent,
      storage,
      null,
      0,
      // A finished game's save still names its deal, so the next deal walks on from it.
      saved?.session.seed,
    );
    try {
      unawaited(controller._save());
    } on Object {
      // Nobody gets this controller, so nobody else could stop its lifecycle listener.
      controller.dispose();
      rethrow;
    }
    return controller;
  }

  final Rules<O, D, S, M> rules;

  final int Function(O options, int? previous) _newSeed;

  final O Function() _newOptions;

  Session<O, D, S, M> _session;

  final StatsController? _stats;

  /// The results recorded so far, read fresh each time; empty for a controller without stats.
  Stats get stats => _stats?.stats ?? const Stats();

  /// Forgets every result recorded for this game, under each stats key: the player reset them.
  /// The game being played is not touched, and still counts when it ends. Notifies nobody: the
  /// board did not change.
  void clearStats() => _stats?.clear(rules.id);

  final int Function() _nowMs;

  final O Function(O options)? _withoutCheck;

  /// Whether the real deal is being made for the first group (§4): from that group until the
  /// new game is played, or [cancel], [playWithoutCheck], [newGame] or [dispose] stops it. Play
  /// is refused meanwhile. Its own listenable, as it changes nothing on the board.
  ValueListenable<bool> get generating => _generating;
  final _generating = ValueNotifier(false);

  /// The deal being made while [generating]; null otherwise.
  IsolateJob<D>? _dealing;

  /// The first group, kept while [generating] for [playWithoutCheck].
  List<M>? _firstGroup;

  final Opponent<O, D, S, M>? _opponent;

  /// Whether the computer is finding its move: from the change that gave it the turn until its
  /// move is played, or [undo], [newGame] or [dispose] stops it. Play is refused meanwhile. Its
  /// own listenable, as it changes nothing on the board.
  ValueListenable<bool> get thinking => _thinking;
  final _thinking = ValueNotifier(false);

  /// The computer's search while [thinking], until its move has arrived.
  IsolateJob<M>? _search;

  /// The rest of the computer's wait (see [Opponent.pace]) once its move has arrived early.
  Timer? _pace;

  /// Where the game is saved; null for a game kept in memory only.
  final AppStorage? _storage;

  late final AppLifecycleListener _lifecycle;

  /// The play time of this game; a new game starts at 0, a loaded one at its saved time.
  Clock _clock;

  /// False while the app is hidden and once the controller is disposed: its screen is gone.
  ///
  /// The lifecycle listener only reports changes, so a controller built while the app is hidden
  /// (sent away while its save loads) starts from the state the binding already knows. No state
  /// yet, resumed and inactive (a call, the app switcher) count as on screen.
  bool _onScreen = switch (WidgetsBinding.instance.lifecycleState) {
    null || AppLifecycleState.resumed || AppLifecycleState.inactive => true,
    AppLifecycleState.hidden ||
    AppLifecycleState.paused ||
    AppLifecycleState.detached => false,
  };

  /// The play time in the newest save requested, so that hiding the app can tell whether the
  /// file's time is behind. A loaded game's file holds its time, like [_savedRevision].
  int _savedElapsedMs;

  /// Counts the changes to the game, so that hiding the app can tell whether the file is
  /// behind.
  int _revision = 0;

  /// The [_revision] the newest save was requested for, or -1 once that save failed. A loaded
  /// game is what its file holds, so both start equal.
  int _savedRevision = 0;

  /// The board as it stands now: what the screen draws once any step animation is over.
  S get state => _session.state;

  /// The number the deal was made from; the next new game is picked from it.
  int get seed => _session.seed;

  /// The options this game was dealt with: those of the next game may already differ, while
  /// the player keeps playing this one (a screen shows this game's, as Sudoku's level).
  O get options => _session.options;

  /// The deal of this game. A screen may show part of it: chess marks the computer's first
  /// move, which its deal holds (docs/games/chess.md §4).
  D get deal => _session.deal;

  /// The groups played so far, oldest first, as the save holds them. A screen may count them
  /// or mark the last move (chess's result card and last-move tint, also after a resume).
  List<List<M>> get groups => _session.groups;

  /// Whether a group was ever played in this game; undo keeps it (§6). While it is
  /// true and [outcome] is still [Outcome.playing], a new game abandons this one, so the screen
  /// asks the player first.
  bool get started => _session.started;

  /// Whether the game is still being played or was won, lost or drawn. A finished game takes no
  /// move or undo (§6); only [newGame] leaves it.
  Outcome get outcome => rules.outcome(_session.state);

  bool get canUndo => _session.canUndo;

  /// The play time of this game in milliseconds. Once the game is finished the clock has
  /// stopped, so this is the time to show with the result.
  int get elapsedMs => _clock.elapsedMs(_nowMs());

  /// Plays [group] as one unit (see [Session.play]) and returns the state after each of its
  /// moves, so the screen can animate the steps; [state] is already the last of them. Returns
  /// null, changes nothing and notifies nobody when the group is empty or any move is refused.
  ///
  /// For a fresh game that deals on its first move it returns null too, and starts making the
  /// deal around the group's first move (see [generating]). Once the deal arrives, the group is
  /// played on it as the first group of a new game, and listeners are called; if it is refused
  /// there too, the game stays fresh.
  ///
  /// Against the computer, it returns null too while it is the computer's turn: while it is
  /// [thinking], and after its search failed, when only [undo] or [newGame] go on.
  List<S>? play(List<M> group) {
    if (_generating.value || _opponentToMove || group.isEmpty) return null;
    if (_dealsOnFirstMove != null && !started) {
      _deal(group, _session.options);
      return null;
    }
    final steps = _session.play(group);
    if (steps != null) _changed();
    return steps;
  }

  /// Takes back the last group, auto-moves included. Returns whether it did.
  ///
  /// Against the computer it takes back groups until it is the player's turn again
  /// (docs/games/chess.md §9): while the computer is [thinking], it stops it and takes back the
  /// player's group; otherwise the computer's reply and the player's group before it. Either way
  /// it saves and notifies once, as for one group.
  bool undo() {
    if (!canUndo) return false;
    _stopThinking();
    do {
      _session.undo();
    } while (_opponentToMove && canUndo);
    _changed();
    return true;
  }

  /// Deals a new game with a new deal number. Always allowed: asking before abandoning a started
  /// game is the screen's part (see [started]). A started game that isn't over is recorded as
  /// lost (§6); a fresh one is only re-dealt, and a finished one was recorded when it ended.
  void newGame() {
    _stopDeal();
    _stopThinking();
    final abandoned = started && outcome == Outcome.playing
        ? _result(Outcome.lost)
        : null;
    _session = _dealt(rules, _newOptions(), _newSeed, _session.seed);
    _clock = const Clock();
    _changed(abandoned: abandoned);
  }

  /// Stops making the deal and stays on the empty board, with a new deal number so that the next
  /// first move doesn't wait for the same search again. Does nothing unless [generating].
  void cancel() {
    if (!_stopDeal()) return;
    _session = _dealt(rules, _session.options, _newSeed, _session.seed);
    _changed();
  }

  /// Stops making the deal and makes a quick one around the same first group instead, with the
  /// options `withoutCheck` gives (see the constructor); the new game keeps those options. Does
  /// nothing unless [generating] and the controller has `withoutCheck`.
  void playWithoutCheck() {
    final withoutCheck = _withoutCheck;
    final group = _firstGroup;
    if (withoutCheck == null || group == null) return;
    _stopDeal();
    _deal(group, withoutCheck(_session.options));
  }

  /// Stops the clock, making a deal and the computer, and saves the game's time: the screen is
  /// gone.
  @override
  void dispose() {
    _stopDeal();
    _stopThinking();
    _generating.dispose();
    _thinking.dispose();
    _hide();
    _lifecycle.dispose();
    super.dispose();
  }

  DealsOnFirstMove<O, D, M>? get _dealsOnFirstMove => switch (rules) {
    final DealsOnFirstMove<O, D, M> d => d,
    _ => null,
  };

  /// Makes the real deal for [group] with [options] in an isolate of its own, which [_stopDeal]
  /// can kill however long the search runs.
  void _deal(List<M> group, O options) {
    final seed = _session.seed;
    _firstGroup = group;
    _generating.value = true;
    _dealing = IsolateJob(
      _dealOnFirstMove(_dealsOnFirstMove!, options, seed, group.first),
      onResult: (deal) {
        _stopDeal();
        final session = Session(
          rules: rules,
          options: options,
          seed: seed,
          deal: deal,
        );
        if (session.play(group) == null) return;
        _session = session;
        _changed();
      },
      onError: (error, stack) {
        // The game stays fresh.
        _stopDeal();
        _reportError(error, stack, 'while dealing the ${rules.id} game');
      },
    );
  }

  /// Kills the deal being made, if any, and returns whether there was one.
  bool _stopDeal() {
    final dealing = _dealing;
    if (dealing == null) return false;
    dealing.stop();
    _dealing = _firstGroup = null;
    _generating.value = false;
    return true;
  }

  bool get _opponentToMove => _opponent?.toMove(state) ?? false;

  /// Starts the computer on its move when the game is being played and it is the computer's
  /// turn: its search in an isolate of its own, which [_stopThinking] can kill however long it
  /// runs. Its move is played once both the search and its pace are over (chess.md §8.7).
  void _thinkIfItsTurn() {
    final opponent = _opponent;
    if (opponent == null ||
        _thinking.value ||
        outcome != Outcome.playing ||
        !opponent.toMove(state)) {
      return;
    }
    final before = state;
    final since = Stopwatch()..start();
    _thinking.value = true;
    _search = IsolateJob(
      _moveIn(opponent.move, _session.options, _session.deal, before),
      onResult: (move) {
        _search = null;
        final wait = opponent.pace(before, move) - since.elapsed;
        if (wait > Duration.zero) {
          _pace = Timer(wait, () => _computerPlays(move));
        } else {
          _computerPlays(move);
        }
      },
      onError: (error, stack) {
        _stopThinking();
        _reportError(error, stack, _thinkingContext);
      },
    );
  }

  /// Plays the computer's [move] as a group of its own.
  void _computerPlays(M move) {
    _stopThinking();
    if (_session.play([move]) != null) {
      _changed();
      return;
    }
    // A bug in the game's opponent. Reported, or the player would wait for a move that never
    // comes; Undo and New game still go on.
    _reportError(
      StateError(
        'the computer chose a refused move: ${rules.encodeMove(move)}',
      ),
      StackTrace.current,
      _thinkingContext,
    );
  }

  String get _thinkingContext =>
      "while finding the computer's move in the ${rules.id} game";

  /// Stops the computer's search, or its wait, if it is [thinking].
  void _stopThinking() {
    if (!_thinking.value) return;
    _search?.stop();
    _search = null;
    _pace?.cancel();
    _pace = null;
    _thinking.value = false;
  }

  void _reportError(Object error, StackTrace stack, String context) =>
      FlutterError.reportError(
        FlutterErrorDetails(
          exception: error,
          stack: stack,
          library: 'session',
          context: ErrorDescription(context),
        ),
      );

  /// Saves, then records [abandoned] or the game's own end once that save has landed, so the
  /// stats never get ahead of the save (see the class comment). Both are queued before
  /// notifying, so a listener that throws cannot cost the player the move or the result.
  /// Only the group that ends the game gets here with a finished outcome: a finished game
  /// takes no move or undo, so it is recorded once. The computer starts before the screen is
  /// told, so the screen never draws the computer's turn without [thinking].
  void _changed({_Result? abandoned}) {
    _revision++;
    _runClock();
    final ended = outcome == Outcome.playing
        ? abandoned
        : _result(outcome, timeMs: elapsedMs);
    final saved = _save();
    if (ended != null) {
      unawaited(_recordWhenSaved(saved, ended));
    } else {
      unawaited(saved);
    }
    _thinkIfItsTurn();
    notifyListeners();
  }

  /// The game as it is now with [result], taken before [newGame] replaces it; null when its
  /// options are not counted (a null stats key), so nothing is recorded for it.
  _Result? _result(Outcome result, {int? timeMs}) =>
      switch (rules.statsKey(_session.options)) {
        final key? => (key: key, result: result, timeMs: timeMs),
        null => null,
      };

  /// Starts or stops the clock to match the game and the screen: it runs only while both say so.
  void _runClock() {
    final now = _nowMs();
    _clock = _onScreen && started && outcome == Outcome.playing
        ? _clock.start(now)
        : _clock.pause(now);
  }

  void _show() {
    _onScreen = true;
    _runClock();
  }

  /// Force-stop and low-memory kills give no callback at all, which is why every change saves
  /// at once. Hiding is the last chance to fix a save that failed, and to save the play time
  /// since the last change.
  void _hide() {
    _onScreen = false;
    _runClock();
    if (_savedRevision != _revision || _savedElapsedMs != elapsedMs) {
      unawaited(_save());
    }
  }

  /// Queues the save of the game as it is now. A finished game is saved too, not deleted:
  /// [load] drops it without recording it again (§6), and until it lands the file must not
  /// fall back to the game before the end, which a kill could then give back to be won again.
  ///
  /// Completes with whether the game is on disk: true once the write (or a newer one that
  /// replaced it) has landed, and at once for a game kept in memory only; false when it failed.
  Future<bool> _save() {
    final storage = _storage;
    if (storage == null) return Future.value(true);
    final revision = _savedRevision = _revision;
    final elapsed = _savedElapsedMs = elapsedMs;
    final done = storage.writeJson(
      _saveName(rules.id),
      SaveCodec(rules).encode(_session, elapsedMs: elapsed),
    );
    return _reportFailure(done, revision);
  }

  /// Records [result] once [saved] says the game is on disk (see the class comment). A game kept
  /// in memory only records at once, as nothing can give it back.
  Future<void> _recordWhenSaved(Future<bool> saved, _Result result) async {
    if (_storage != null && !await saved) return;
    _stats?.record(
      rules.id,
      result.key,
      result: result.result,
      timeMs: result.timeMs,
    );
  }

  /// A save runs after the action that asked for it has returned, so a failure cannot reach the
  /// screen as an exception; it goes to Flutter's error reporting instead, like other errors
  /// nobody can catch. Errors (bugs) are not caught here and stay uncaught.
  Future<bool> _reportFailure(Future<void> save, int revision) async {
    try {
      await save;
      return true;
    } on Exception catch (exception, stack) {
      // Unless a newer save is on its way, the file is behind the game now.
      if (_savedRevision == revision) _savedRevision = -1;
      _reportError(exception, stack, 'while saving the ${rules.id} game');
      return false;
    }
  }
}

/// One ended game, as [StatsController.record] takes it.
typedef _Result = ({String key, Outcome result, int? timeMs});

String _saveName(String gameId) => 'saves/$gameId.json';

Session<O, D, S, M> _dealt<O, D, S, M>(
  Rules<O, D, S, M> rules,
  O options,
  int Function(O options, int? previous) newSeed,
  int? previous,
) {
  final seed = newSeed(options, previous);
  return Session(
    rules: rules,
    options: options,
    seed: seed,
    deal: rules.deal(options, seed),
  );
}

/// The deal to make in the isolate, built here so that the closure holds only what it names and
/// not the controller, which can't be sent.
D Function() _dealOnFirstMove<O, D, M>(
  DealsOnFirstMove<O, D, M> rules,
  O options,
  int seed,
  M first,
) =>
    () => rules.dealOnFirstMove(options, seed, first);

/// The computer's move to find in the isolate, built here for the same reason as
/// [_dealOnFirstMove].
M Function() _moveIn<O, D, S, M>(
  M Function(O options, D deal, S state) move,
  O options,
  D deal,
  S state,
) =>
    () => move(options, deal, state);

/// `dart:math`'s [Random] is banned from core because its output may change between SDK
/// releases, which would change what a deal number means. Picking the number is different: it
/// only has to be unpredictable, never reproducible. The engine's `Rng` turns it into the same
/// deal everywhere, and a save keeps the deal itself.
final _random = Random();

/// A random deal number, a uint32; [options] and [previous] don't matter to it. The default
/// `newSeed`, and the start of a game's own walk when there is no previous deal.
int randomSeed([Object? options, int? previous]) => _random.nextInt(seedCount);

/// Started the first time a clock asks; only differences between its readings count.
final _stopwatch = Stopwatch()..start();

int _monotonicMs() => _stopwatch.elapsedMilliseconds;
