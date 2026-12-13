import '../../../engine/rng.dart';

/// What the deal's `bot` seed decides for one game (docs/games/chess.md §8.2, §8.3, §8.5,
/// §8.6): the salts its rolls are mixed with, its taste, and how long it stays in the book.
///
/// Everything is drawn once from `Rng(seed)`, in this order. The rolls themselves are a hash
/// of a salt, the position key and the move ([roll]), not a stream: the bot must give the same
/// answer for a position however many times, and in whatever order, its search reaches it.
final class BotSeed {
  factory BotSeed(int seed) {
    final rng = Rng(seed);
    int salt() => rng.nextUint32() << 32 | rng.nextUint32();
    // Each taste is a whole number in a small range, drawn evenly.
    int pick(int low, int high) => low + rng.nextInt(high - low + 1);
    return BotSeed._(
      overlookSalt: salt(),
      pickSalt: salt(),
      noiseSalt: salt(),
      bookSalt: salt(),
      bookThreshold: rng.nextUint32(),
      taste: Taste(
        pawnPush: pick(0, 4),
        earlyQueen: pick(0, 20),
        trades: pick(-3, 6),
        mobility: pick(85, 115),
        kingSafety: pick(85, 115),
      ),
    );
  }

  const BotSeed._({
    required this.overlookSalt,
    required this.pickSalt,
    required this.noiseSalt,
    required this.bookSalt,
    required this.bookThreshold,
    required this.taste,
  });

  /// Mixed into the roll that decides whether a move is overlooked (§8.2).
  final int overlookSalt;

  /// Mixed into the roll that picks among near-best moves (§8.3).
  final int pickSalt;

  /// Mixed into the noise on the positional score of levels 1–3 (§8.5).
  final int noiseSalt;

  /// Mixed into the roll that picks among the book moves of a position (§8.6).
  final int bookSalt;

  /// The game's one book roll, uniform in [0, 2^32): the bot plays its k-th move from the
  /// book while this stays below chance^k (§8.6, "once out, out", see `opening.dart`).
  final int bookThreshold;

  /// This game's leanings (§8.5).
  final Taste taste;
}

/// How one game's bot leans (sheet §8.5): small tilts of its positional judgement, so two
/// games at one level don't play alike. Only the bot's own side gets the asymmetric ones: they
/// are what it likes, not what it expects of its opponent.
final class Taste {
  const Taste({
    required this.pawnPush,
    required this.earlyQueen,
    required this.trades,
    required this.mobility,
    required this.kingSafety,
  });

  /// No leaning: the plain evaluation, for tests and tools.
  static const none = Taste(
    pawnPush: 0,
    earlyQueen: 0,
    trades: 0,
    mobility: 100,
    kingSafety: 100,
  );

  /// Centipawns per rank its own pawns have advanced, in the middlegame.
  final int pawnPush;

  /// Centipawns for having its queen off her home square, in the middlegame.
  final int earlyQueen;

  /// Centipawns per piece (not pawn) gone from the board: above 0 it likes trades.
  final int trades;

  /// Per cent of the mobility and king-safety weights (both sides).
  final int mobility;
  final int kingSafety;
}

/// A hash of [salt], [key] and [move]: the same three numbers always give the same 64 bits,
/// and nearby inputs give unrelated ones (SplitMix64's finaliser over a mix of the three).
int roll(int salt, int key, int move) {
  var x = salt ^ key ^ (move + 1) * -7046029254386353131; // 0x9E3779B97F4A7C15
  x = (x ^ (x >>> 30)) * -4658895280553007687; // 0xBF58476D1CE4E5B9
  x = (x ^ (x >>> 27)) * -7723592293110705685; // 0x94D049BB133111EB
  return x ^ (x >>> 31);
}
