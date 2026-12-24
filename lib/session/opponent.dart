/// A computer that plays one side of a game against the player (docs/games/chess.md §8, §12),
/// as a game's registry entry gives it to its `SessionController`. Type parameters as for
/// `Rules`: options, deal, state, move.
///
/// The same game played by two people on one phone keeps its opponent: [toMove] is false in
/// every state of such a game, so the computer never plays.
final class Opponent<O, D, S, M> {
  const Opponent({
    required this.toMove,
    required this.move,
    required this.pace,
  });

  /// Whether it is the computer's turn in [state]. The computer starts only while the game is
  /// being played, but this may be asked of any state.
  final bool Function(S state) toMove;

  /// The computer's move in [state], in the game dealt [deal] with [options]. Pure: the same
  /// arguments give the same move, so a resumed game gets the move it was waiting for.
  ///
  /// It runs in an isolate of its own, which is killed when the player undoes, starts a new game
  /// or leaves. It is sent there with its arguments, so it must be a top-level or static
  /// function: a closure would carry whatever it holds, which may not be sendable.
  final M Function(O options, D deal, S state) move;

  /// How long the computer takes at least to play [move] in [state], counted from when it began
  /// to think: the move is played once both the search and this wait are over, so a move found
  /// at once doesn't snap back like a machine (docs/games/chess.md §8.7). It only delays the
  /// move: the move and the save are the same either way.
  final Duration Function(S state, M move) pace;
}
