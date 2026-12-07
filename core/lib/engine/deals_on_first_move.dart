/// The optional interface of a game whose deal waits for the first move (docs/ARCHITECTURE.md
/// §4), such as Minesweeper: the first tap must open an area, and a no-guess board depends on
/// where it starts. Games that deal up front don't implement it.
///
/// Such a game's `Rules.deal` returns an *empty* deal whose start state refuses every move: it
/// can be shown and saved, never played. On the first move the app makes the real deal with
/// [dealOnFirstMove], starts a new `Session` from it and plays that move as its first group, so
/// live play is exactly deal → start → apply(first), and a save replays the same.
///
/// Type parameters: [O] options, [D] deal, [M] move, as in `Rules`.
abstract interface class DealsOnFirstMove<O, D, M> {
  /// The real deal for [seed] around [first], the move that starts the game. Deterministic, and
  /// it draws only from the engine's `Rng`; it may take a while, so the app calls it off the UI
  /// thread. Total: for a move it can't deal around, it returns the empty deal.
  D dealOnFirstMove(O o, int seed, M first);
}
