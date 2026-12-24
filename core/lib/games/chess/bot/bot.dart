/// The chess bot (docs/games/chess.md §8): [botMove] is all the app needs.
library;

import '../board.dart';
import '../book.dart';
import '../move.dart';
import '../state.dart';
import 'levels.dart';
import 'opening.dart';
import 'search.dart';
import 'seed.dart';

/// Where a bot move came from.
enum BotSource {
  /// The opening book (§8.6).
  book,

  /// The only move it saw: nothing to think about.
  only,

  /// Its search.
  search,
}

/// A bot move and how it was found: for tests and for tools such as the ladder (#150).
final class BotThought {
  const BotThought({
    required this.move,
    required this.source,
    this.depth = 0,
    this.nodes = 0,
    this.score = 0,
    this.scores = const [],
  });

  final ChessMove move;
  final BotSource source;

  /// The depth of the search's last complete iteration, its node count, and its score of its
  /// best move (centipawns for the side to move).
  final int depth;
  final int nodes;
  final int score;

  /// Every root move's score in that iteration, best first; exact for the moves within the
  /// level's margin of the best, a bound for the rest.
  final List<RootScore> scores;
}

/// The bot's move in [state] for the side to move, at [level] 1–10, in a game whose deal
/// gave the bot [seed] (sheet §4). Pure and deterministic: the same state, level and seed
/// always give the same move, so it can run in an isolate and run again after a restart.
/// [book] is for tests; the bot uses its own.
///
/// [state] must be a game in progress: throws [ArgumentError] when the side to move has no
/// legal move.
ChessMove botMove(
  ChessState state, {
  required int level,
  required int seed,
  OpeningBook? book,
}) => botThink(state, level: level, seed: seed, book: book).move;

/// [botMove] with what it found on the way.
BotThought botThink(
  ChessState state, {
  required int level,
  required int seed,
  OpeningBook? book,
}) {
  final settings = botLevel(level);
  final botSeed = BotSeed(seed);
  final fromBook = bookMove(state, settings, botSeed, book ?? chessBook);
  if (fromBook != null) {
    return BotThought(move: fromBook, source: BotSource.book);
  }

  final search = Search(state, settings, botSeed);
  final roots = search.rootMoves;
  if (roots.isEmpty) {
    throw ArgumentError.value(state, 'state', 'no legal move to play');
  }
  if (roots.length == 1) {
    return BotThought(move: _decode(roots.single), source: BotSource.only);
  }
  search.run();
  return BotThought(
    move: _decode(_pick(search, settings, botSeed)),
    source: BotSource.search,
    depth: search.depth,
    nodes: search.nodes,
    score: search.bestScore,
    scores: search.scores,
  );
}

/// The move to play from a finished search (sheet §8.3): the best one at a level without a
/// margin, or when it sees a mate either way; otherwise one of the moves scored within the
/// margin of the best, the better ones more often, rolled from the seed and the position.
int _pick(Search search, BotLevel level, BotSeed seed) {
  final best = search.bestScore;
  if (level.margin == 0 || best.abs() >= mateBound || search.scores.isEmpty) {
    return search.bestMove;
  }
  final candidates = [
    for (final s in search.scores)
      if (s.exact && s.score >= best - level.margin) s,
  ];
  if (candidates.length < 2) return search.bestMove;
  // Weight (margin + 1 − loss)²: the best move margin + 1 squared, one at the edge 1.
  int weight(RootScore s) {
    final w = level.margin + 1 - (best - s.score);
    return w * w;
  }

  final total = candidates.fold(0, (sum, s) => sum + weight(s));
  var pick = (roll(seed.pickSalt, search.board.key, 0) >>> 1) % total;
  for (final s in candidates) {
    pick -= weight(s);
    if (pick < 0) return s.move;
  }
  return candidates.last.move;
}

ChessMove _decode(int move) => ChessMove.decode(move & moveCodeMask)!;
