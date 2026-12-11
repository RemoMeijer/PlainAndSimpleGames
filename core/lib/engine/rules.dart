/// How a game stands (docs/ARCHITECTURE.md §4, §6).
///
/// Still [playing], or finished as [won], [lost] or [drawn]. Each game's sheet says what counts
/// as lost and as drawn; a game may never report [lost] or [drawn] (only chess draws). A game
/// that reaches [won], [lost] or [drawn] is finished: the app records its result, and a save of
/// it is dropped on load.
enum Outcome { playing, won, lost, drawn }

/// The one interface every game implements (docs/ARCHITECTURE.md §4).
///
/// Type parameters: [O] options, [D] deal, [S] state, [M] move.
///
/// Everything here must be a total function on untrusted input, because saved data can be
/// garbage: decoders throw only [FormatException], [decodeMove] returns null, [isLegal]
/// returns false, and nothing else may throw.
///
/// A game is fully deterministic except for [deal]. Saves store the deal itself, not the
/// shuffle code, so changing how a deal is made never breaks a save.
abstract interface class Rules<O, D, S, M> {
  /// The game's id, e.g. `'klondike'`. Stable forever: it names the save file and the stats.
  String get id;

  /// Bump this when the meaning of a move or an option changes on purpose, so old saves are
  /// recognised as written for different rules instead of being replayed wrongly.
  int get rulesVersion;

  /// The options a new game starts with, before the player changes anything.
  O get defaultOptions;

  /// Turns options into a plain JSON value (numbers, strings, bools, lists, maps, null).
  /// Settings and saves store this, so its keys and format are stable forever (a change of
  /// meaning needs a [rulesVersion] bump).
  Object? encodeOptions(O o);

  /// The inverse of [encodeOptions]. Throws [FormatException] on bad input, and only that,
  /// because the JSON may come from a damaged or edited file.
  O decodeOptions(Object? json);

  /// The key under which results for these options are counted in the stats. One of a fixed
  /// set per game, stable forever, so stats stay comparable between releases. Null when a game
  /// with these options is not counted at all (chess's two-player games): the app then records
  /// nothing for it, finished or abandoned.
  String? statsKey(O o);

  /// Makes the deal from [seed]: the only random step of a game. It returns plain data (for
  /// Klondike, the deck order). It draws from the engine's `Rng`.
  D deal(O o, int seed);

  /// Turns a deal into a plain JSON value, so a save can store the deal itself. Saves store
  /// this, so its format is stable forever (a change of meaning needs a [rulesVersion] bump).
  Object? encodeDeal(D d);

  /// The inverse of [encodeDeal]. Throws [FormatException] on bad input, and only that.
  D decodeDeal(Object? json);

  /// Builds the first state from the options and the deal. Deterministic. It copies into the
  /// state everything [apply] needs from the options, so that a move never depends on a
  /// setting the player can change later.
  ///
  /// Throws [FormatException], and only that, when [deal] doesn't fit [o] (say a mine outside
  /// the board). Only a decoded deal can be wrong, and `SaveCodec` refuses such a save.
  S start(O o, D deal);

  /// Encodes a move as a non-negative int below 2^32. This int is what saves store, so it is
  /// stable forever (a change of meaning needs a [rulesVersion] bump).
  int encodeMove(M m);

  /// The inverse of [encodeMove]. Returns null for any code that is not a valid move, however
  /// odd the code: it never throws.
  M? decodeMove(int code);

  /// Whether [m] may be played in [s]. Total: it never throws and answers false for anything
  /// illegal, even a move decoded from a bad file.
  bool isLegal(S s, M m);

  /// Plays [m] in [s] and returns the new state. Pure: it never mutates [s], and it reuses the
  /// parts of [s] the move did not touch, so undo is going back one state and a repaint check
  /// is `!identical(old, new)`. Callers only apply moves for which [isLegal] returned true.
  S apply(S s, M m);

  /// Whether the game in [s] is still [Outcome.playing], or has been won, lost or drawn.
  Outcome outcome(S s);

  /// A uint32 hash of [s]: FNV-1a (the engine's `Fnv32`) over every field that affects
  /// legality. Saves use it to verify a replay. Never `hashCode`, which is not stable between
  /// runs.
  int hash(S s);
}
