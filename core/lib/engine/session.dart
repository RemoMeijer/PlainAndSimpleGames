import 'rules.dart';

/// One move group as played: the moves, kept for saves, and the state after the last of them,
/// so that undo is a step back instead of a replay.
typedef _Group<S, M> = ({List<M> moves, S state});

/// One game's history (docs/ARCHITECTURE.md §5): the options, seed and deal it was made from, its
/// start state, and per move group the moves and the state after them.
///
/// One player action is one group: the player's move plus the auto-moves it triggered, which
/// the game's own pure functions compute and the app appends (§6). The session never computes
/// moves itself, so it is the same for every game. Undo takes back a whole group only, and
/// adds no moves.
///
/// A finished game ([Rules.outcome] is not [Outcome.playing]) is frozen: no move or undo
/// changes it. The app records its result once the save that ends it has landed (§6), and
/// a finished save is dropped on load, so anything that brought it back into play would count
/// the same game twice.
final class Session<O, D, S, M> {
  /// The game made from [deal], which is `rules.deal(options, seed)` for a new game. The deal
  /// is passed in rather than made here because a save stores the deal itself, and a loaded
  /// game must use it even if the shuffle code has changed since (§4, §7).
  ///
  /// [started] is false for a new game. A loaded game passes the saved flag, because a game
  /// that was undone back to its start is started but has no groups to replay.
  Session({
    required this.rules,
    required this.options,
    required this.seed,
    required this.deal,
    this._started = false,
  }) : startState = rules.start(options, deal);

  final Rules<O, D, S, M> rules;
  final O options;

  /// The number the deal was made from. Saves keep it so the next deal can be picked from it
  /// (a game may walk on from the previous number); the game itself depends only on [deal].
  final int seed;

  final D deal;

  /// The state before any group.
  final S startState;

  final List<_Group<S, M>> _played = [];

  bool _started;

  /// The state after the last group, or [startState] when there is none.
  S get state => _played.isEmpty ? startState : _played.last.state;

  /// The moves of every played group, oldest first: what a save stores (§7). An unmodifiable
  /// copy, so nothing outside can change the history the states were built from.
  List<List<M>> get groups =>
      List.unmodifiable([for (final group in _played) group.moves]);

  /// Whether a group was ever played in this game (§6): it decides between "Fresh" and
  /// "Playing", so whether leaving the game counts as abandoned. Undo keeps it: a game
  /// undone back to its start is still one the player has begun.
  bool get started => _started;

  bool get canUndo => _played.isNotEmpty && !_isFinished;

  bool get _isFinished => rules.outcome(state) != Outcome.playing;

  /// Plays [group] as one unit: each move must be legal in the state the moves before it left,
  /// and no move may follow the end of the game, not even later in the same group.
  ///
  /// Returns null, and changes nothing, when [group] is empty or any move is refused. It never
  /// throws for an illegal move, because the save loader replays untrusted groups through here
  /// (§5). On success it returns the state after each move, in order, so the screen can
  /// animate the steps and work out their events (§8). Only the last of them is kept.
  List<S>? play(List<M> group) {
    if (group.isEmpty) return null;
    final steps = <S>[];
    var current = state;
    for (final move in group) {
      if (rules.outcome(current) != Outcome.playing ||
          !rules.isLegal(current, move)) {
        return null;
      }
      current = rules.apply(current, move);
      steps.add(current);
    }
    _played.add((moves: List.unmodifiable(group), state: current));
    _started = true;
    return steps;
  }

  /// Takes back the last group, auto-moves included, and returns whether it did. Refused when
  /// nothing was played or the game is finished (§6).
  bool undo() {
    if (!canUndo) return false;
    _played.removeLast();
    return true;
  }
}
