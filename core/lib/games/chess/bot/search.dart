import 'dart:typed_data';

import '../board.dart';
import '../pieces.dart';
import '../state.dart';
import 'eval.dart';
import 'levels.dart';
import 'overlook.dart';
import 'seed.dart';

/// The score of mate on the board: a mate found `n` plies from the root scores
/// `mateScore - n`, so a shorter mate is a better one.
const mateScore = 30000;

/// Scores beyond this are mates.
const mateBound = mateScore - maxPly;

/// How deep any line may go, extensions and quiescence included.
const maxPly = 64;

const _infinity = 32000;

/// How many captures in a row quiescence follows across the whole board; after that only the
/// exchange on the last square. Ordinary positions settle sooner; without it a board with
/// many queens would use up the budget before the first ply is done.
const _wideCaptures = 6;

/// A root move as the last completed search iteration saw it.
typedef RootScore = ({int move, int score, bool exact});

/// One level's alpha-beta search for one move (docs/games/chess.md §8.4): iterative
/// deepening up to the level's depth, stopped by its node budget; a transposition table,
/// killer moves and capture ordering (most valuable victim, least valuable attacker); mate
/// scores; quiescence after the last ply; and, at levels 1–7, the blind spots (§8.2) on both
/// sides' moves.
///
/// Pure and deterministic: the same state, level and seed visit the same nodes in the same
/// order. Up to level 8 every score is a function of the position, the last move's square
/// and the depth alone, so a score inside the search window is exact whatever the window was
/// (the transposition table takes an entry only at its own depth, and nothing is pruned by
/// the window): the near-best picks (§8.3) rely on it. The one gap, left for speed: after the
/// last ply, a stalemated side that is well ahead is taken at its material, not as a draw.
final class Search {
  Search(ChessState state, this.level, BotSeed seed)
    : board = state.toBoard(),
      _overlook = level.overlook == null
          ? null
          : Overlook(level.overlook!, seed.overlookSalt),
      _evaluator = Evaluator(
        level,
        seed.taste,
        botIsWhite: state.whiteToMove,
        noiseSalt: seed.noiseSalt,
      ),
      _rootLastTo = state.lastMove?.to ?? -1,
      _botIsWhite = state.whiteToMove,
      _gameKeys = _keysBefore(state),
      _tagLast = level.overlook != null || !level.fullQuiescence,
      budget = level.budget {
    var bits = 12;
    while (bits < 17 && (1 << bits) < level.budget ~/ 4) {
      bits++;
    }
    _ttMask = (1 << bits) - 1;
    _ttKeys = Int64List(1 << bits);
    _ttMoves = Int32List(1 << bits);
    _ttScores = Int32List(1 << bits);
    _ttDepths = Int8List(1 << bits);
    _ttFlags = Int8List(1 << bits);
  }

  /// The position, changed in place while searching and back as it was after each call.
  final Board board;
  final BotLevel level;
  final Overlook? _overlook;
  final Evaluator _evaluator;
  final int _rootLastTo;
  final bool _botIsWhite;

  /// The keys of the game's positions before the root, newest first, as far back as one can
  /// still repeat.
  final Int64List _gameKeys;

  /// Whether scores depend on the last move's square (blind spots, the narrow quiescence), so
  /// the table must tell positions apart by it.
  final bool _tagLast;

  /// The most nodes this search may visit; [run] stops when they are used up.
  int budget;

  /// Nodes visited so far.
  int nodes = 0;
  bool _aborted = false;

  final _moves = Int32List(maxMoves * (maxPly + 2));
  final _order = Int32List(maxMoves * (maxPly + 2));
  final _killers = Int32List(2 * (maxPly + 2));
  final _history = Int32List(64 * 64);
  final _pathKeys = Int64List(maxPly + 2);

  late final int _ttMask;
  late final Int64List _ttKeys;
  late final Int32List _ttMoves;
  late final Int32List _ttScores;
  late final Int8List _ttDepths;
  late final Int8List _ttFlags;

  /// The root moves the bot sees (§8.2), with flags.
  late final List<int> rootMoves = _seenRootMoves();

  /// The depth of the last completed iteration of [run], 0 before.
  int depth = 0;

  /// The best move [run] found (with flags), its score, and every root move's score in the
  /// last completed iteration, best first.
  int bestMove = 0;
  int bestScore = 0;
  List<RootScore> scores = const [];

  static Int64List _keysBefore(ChessState state) {
    final keys = <int>[];
    for (
      var node = state.history.previous;
      node != null;
      node = node.previous
    ) {
      keys.add(node.key);
    }
    return Int64List.fromList(keys);
  }

  List<int> _seenRootMoves() {
    final n = board.generate(_moves, 0);
    final all = [for (var i = 0; i < n; i++) _moves[i]];
    final overlook = _overlook;
    if (overlook == null || board.inCheck) return all;
    final seen = [
      for (final move in all)
        if (_sees(overlook, move, _rootLastTo)) move,
    ];
    // Someone who sees no move at all looks again, harder.
    return seen.isEmpty ? all : seen;
  }

  /// Whether the side to move, not in check, sees [move]. Leaves the board as it was.
  bool _sees(Overlook overlook, int move, int lastTo) {
    if (Overlook.alwaysSeen(board, move, lastTo)) return true;
    var z = overlook.hardness(board, move, lastTo);
    final key = board.key;
    final bots = board.whiteToMove == _botIsWhite;
    board.make(move);
    final check = board.inCheck;
    if (check) z += OverlookWeights.check;
    var seen = !overlook.overlooked(key, move, z);
    // From level 2 the bot always sees its own mate in one (sheet §13). Only a check the roll
    // would hide needs the test; the slot after the deepest ply's is free for it.
    if (!seen && check && bots && level.seesMateInOne) {
      seen =
          board.generate(_moves, (maxPly + 1) * maxMoves) ==
          (maxPly + 1) * maxMoves;
    }
    board.unmake();
    return seen;
  }

  /// The level's liking for giving check, for a root move (§8.5).
  int _rootBonus(int move) {
    if (level.checkBonus == 0) return 0;
    board.make(move);
    final check = board.inCheck;
    board.unmake();
    return check ? level.checkBonus : 0;
  }

  /// Iterative deepening from depth 1 to the level's depth, until the budget runs out or a
  /// mate is certain. Each iteration scores every root move with a window reaching the level's
  /// margin below the best (§8.3), so the scores within it are exact. Afterwards [bestMove],
  /// [bestScore], [scores] and [depth] tell the result.
  void run() {
    final moves = _likelyFirst(rootMoves);
    bestMove = moves.first;
    _pathKeys[0] = board.key;
    for (var d = 1; d <= level.depth; d++) {
      final found = <RootScore>[];
      var best = -_infinity;
      var bestIndex = -1;
      for (var i = 0; i < moves.length; i++) {
        final move = moves[i];
        final bonus = _rootBonus(move);
        final to = (move >> 6) & 63;
        // Scores above `lower` (before the bonus) are wanted exactly: the best so far, or
        // anything within the margin below it.
        final lower = i == 0
            ? -_infinity
            : (level.margin > 0 ? best - level.margin - 1 : best) - bonus;
        board.make(move);
        var score = i == 0
            ? -_search(d - 1, 1, -_infinity, _infinity, to)
            : -_search(d - 1, 1, -lower - 1, -lower, to);
        if (i > 0 && score > lower && !_aborted) {
          score = -_search(d - 1, 1, -_infinity, -lower, to);
        }
        board.unmake();
        if (_aborted) break;
        final exact = score > lower;
        found.add((move: move, score: score + bonus, exact: exact));
        if (score + bonus > best) {
          best = score + bonus;
          bestIndex = i;
        }
      }
      if (_aborted) {
        // A move that beat the previous best on a full search at the new depth is better than
        // what the last full iteration knew; the near-best picks need a whole iteration. When
        // even the first one was cut short (a board full of queens), its best so far is all
        // there is.
        if (bestIndex >= 0 &&
            (d == 1 || (level.margin == 0 && bestIndex > 0))) {
          bestMove = moves[bestIndex];
          bestScore = best;
        }
        break;
      }
      depth = d;
      // The best move is the one whose exact score set [best]. A move that failed low may
      // carry a bound equal to it, so ties go to exact scores, then to the earlier move (Dart's
      // sort is not stable).
      final order = List.generate(found.length, (i) => i)
        ..sort((a, b) {
          final x = found[a];
          final y = found[b];
          if (x.score != y.score) return y.score.compareTo(x.score);
          if (x.exact != y.exact) return x.exact ? -1 : 1;
          return a.compareTo(b);
        });
      scores = [for (final i in order) found[i]];
      bestMove = moves[bestIndex];
      bestScore = best;
      moves
        ..clear()
        ..addAll(scores.map((s) => s.move));
      if (best.abs() >= mateBound && mateScore - best.abs() <= d) break;
    }
  }

  /// [moves] with the captures of the biggest pieces first, so that a search cut short has
  /// looked at those.
  List<int> _likelyFirst(List<int> moves) {
    _moves.setAll(0, moves);
    _orderMoves(0, moves.length, 0, 0);
    return [for (var i = 0; i < moves.length; i++) _pickNext(i, moves.length)];
  }

  /// Exact scores of every root move the bot sees, each by its own full-window search to
  /// [depth] plies: the reference the near-best picks are checked against (sheet §13).
  List<RootScore> fullWindowScores(int depth) {
    budget = 1 << 50;
    _pathKeys[0] = board.key;
    return [
      for (final move in rootMoves)
        () {
          final bonus = _rootBonus(move);
          board.make(move);
          final score = -_search(
            depth - 1,
            1,
            -_infinity,
            _infinity,
            (move >> 6) & 63,
          );
          board.unmake();
          return (move: move, score: score + bonus, exact: true);
        }(),
    ];
  }

  /// Whether the position at [ply] repeats an earlier one: a draw (once is enough inside a
  /// search).
  ///
  /// Only levels 9 and 10 also count a repeat of a position earlier in the line being searched:
  /// that makes a score depend on the way the search came to a position, and the near-best
  /// picks of levels 5–8 need scores that depend on the position alone (see [Search]). The
  /// root and the game's positions are the same for every line, so they count everywhere.
  bool _repeats(int ply) {
    final quiet = board.quiet;
    final key = board.key;
    if (level.prune) {
      for (var back = 2; back <= quiet && back <= ply; back += 2) {
        if (_pathKeys[ply - back] == key) return true;
      }
    } else if (ply >= 2 && quiet >= ply && _pathKeys[0] == key) {
      return true;
    }
    final game = _gameKeys;
    for (var k = 0; k < game.length && ply + k + 1 <= quiet; k++) {
      if ((ply + k + 1).isEven && game[k] == key) return true;
    }
    return false;
  }

  int _search(int depth, int ply, int alpha, int beta, int lastTo) {
    _pathKeys[ply] = board.key;
    final inCheck = board.inCheck;
    if (_repeats(ply)) return 0;
    if (board.quiet >= 100) {
      // The fifty-move draw, unless the hundredth ply mated (sheet §6).
      final mated =
          inCheck && board.generate(_moves, ply * maxMoves) == ply * maxMoves;
      return mated ? -mateScore + ply : 0;
    }
    if (inCheck) depth++;
    if (depth <= 0 || ply >= maxPly) {
      return _quiesce(ply, alpha, beta, lastTo);
    }
    if (++nodes > budget) {
      _aborted = true;
      return 0;
    }

    var key = _tagLast ? board.key ^ _lastTags[lastTo + 1] : board.key;
    // Where a line could still reach the fifty-move draw, how far away it is decides the score.
    if (board.quiet > 100 - maxPly) key ^= roll(_quietTag, board.quiet, 0);
    final slot = key & _ttMask;
    var ttMove = 0;
    if (_ttKeys[slot] == key) {
      ttMove = _ttMoves[slot];
      final stored = _ttDepths[slot];
      if (stored == depth || (level.prune && stored > depth)) {
        final score = _fromTable(_ttScores[slot], ply);
        final flag = _ttFlags[slot];
        if (flag == _exact ||
            (flag == _lowerBound && score >= beta) ||
            (flag == _upperBound && score <= alpha)) {
          return score;
        }
      }
    }

    final base = ply * maxMoves;
    final end = board.generate(_moves, base);
    if (end == base) return inCheck ? -mateScore + ply : 0;
    _orderMoves(base, end, ttMove, ply);

    final overlook = inCheck ? null : _overlook;
    final alphaBefore = alpha;
    var best = -_infinity;
    var bestMove = 0;
    var searched = 0;
    // A side that sees none of its moves looks again at all of them (as at the root).
    for (var pass = 0; pass < 2 && searched == 0; pass++) {
      final filter = pass == 0 ? overlook : null;
      for (var i = base; i < end; i++) {
        final move = _pickNext(i, end);
        if (filter != null && !_sees(filter, move, lastTo)) continue;
        final to = (move >> 6) & 63;
        final quiet =
            board.squares[to] == empty && move & (enPassantFlag | 0x7000) == 0;
        board.make(move);
        int score;
        if (searched == 0) {
          score = -_search(depth - 1, ply + 1, -beta, -alpha, to);
        } else {
          var reduced = depth - 1;
          if (level.prune &&
              quiet &&
              depth >= 3 &&
              searched >= 3 &&
              !inCheck &&
              !board.inCheck &&
              move != _killers[2 * ply] &&
              move != _killers[2 * ply + 1]) {
            reduced -= searched >= 8 && depth >= 5 ? 2 : 1;
          }
          score = -_search(reduced, ply + 1, -alpha - 1, -alpha, to);
          if (score > alpha && reduced < depth - 1) {
            score = -_search(depth - 1, ply + 1, -alpha - 1, -alpha, to);
          }
          if (score > alpha && score < beta) {
            score = -_search(depth - 1, ply + 1, -beta, -alpha, to);
          }
        }
        board.unmake();
        if (_aborted) return 0;
        searched++;
        if (score > best) {
          best = score;
          bestMove = move;
          if (score > alpha) {
            alpha = score;
            if (score >= beta) {
              if (quiet) _rewardQuiet(move, ply, depth);
              break;
            }
          }
        }
      }
    }

    _ttKeys[slot] = key;
    _ttMoves[slot] = bestMove;
    _ttScores[slot] = _toTable(best, ply);
    _ttDepths[slot] = depth;
    _ttFlags[slot] = best >= beta
        ? _lowerBound
        : best > alphaBefore
        ? _exact
        : _upperBound;
    return best;
  }

  /// Captures until the position is quiet (§8.4): every capture and queen promotion at the
  /// levels with full quiescence, only the exchange on the last move's square below. In
  /// check, every way out. [captures] counts the plies since quiescence began.
  ///
  /// A capture that gives up the taker for less on a defended square mostly loses and is left
  /// out. Not so on the last move's square, at the levels whose scores know that square: a
  /// queen may well take a defended knight there when another piece backs her up, and the bot
  /// must never overlook that its moved piece can be taken (§8.2).
  int _quiesce(int ply, int alpha, int beta, int lastTo, [int captures = 0]) {
    _pathKeys[ply] = board.key;
    if (++nodes > budget) {
      _aborted = true;
      return 0;
    }
    final inCheck = board.inCheck;
    var best = -_infinity;
    if (!inCheck) {
      best = _evaluator.evaluate(board);
      if (best >= beta || ply >= maxPly) return best;
      if (best > alpha) alpha = best;
    }
    final base = ply * maxMoves;
    var end = board.generate(_moves, base);
    if (end == base) return inCheck ? -mateScore + ply : 0;
    if (inCheck && ply >= maxPly) return _evaluator.evaluate(board);

    final sq = board.squares;
    final full = level.fullQuiescence && captures < _wideCaptures;
    // Keep only the moves quiescence looks at, scored for order.
    var kept = base;
    for (var i = base; i < end; i++) {
      final move = _moves[i];
      final to = (move >> 6) & 63;
      final enPassant = move & enPassantFlag != 0;
      final victim = enPassant ? pawn : sq[to] & 7;
      final queening = (move >> 12) & 7 == 4;
      if (!inCheck) {
        if (victim == empty && !(full && queening)) continue;
        if (!full && to != lastTo && !(enPassant && (to ^ 8) == lastTo)) {
          continue;
        }
        if ((move >> 12) & 7 != 0 && !queening) continue;
        final taker = sq[move & 63] & 7;
        if ((to != lastTo || !_tagLast) && _givesUp(taker, victim, to)) {
          continue;
        }
      }
      _moves[kept] = move;
      _order[kept] = victim * 16 - (sq[move & 63] & 7) + (queening ? 128 : 0);
      kept++;
    }
    end = kept;

    final overlook = inCheck ? null : _overlook;
    for (var i = base; i < end; i++) {
      final move = _pickNext(i, end);
      if (overlook != null && !_sees(overlook, move, lastTo)) continue;
      board.make(move);
      final to = (move >> 6) & 63;
      final score = -_quiesce(ply + 1, -beta, -alpha, to, captures + 1);
      board.unmake();
      if (_aborted) return 0;
      if (score > best) {
        best = score;
        if (score > alpha) {
          alpha = score;
          if (score >= beta) break;
        }
      }
    }
    // In check with every way out overlooked can't happen (all are seen); a side with no
    // capture worth looking at keeps its stand-pat score.
    return best;
  }

  /// Whether [taker] taking [victim] on [to] is worth clearly more than it takes and can be
  /// taken back there.
  bool _givesUp(int taker, int victim, int to) =>
      pieceValues[taker] > pieceValues[victim] + 50 &&
      board.isAttacked(to, byWhite: !board.whiteToMove);

  /// Scores the moves at `base ..< end` for order: the table's move first, then captures by
  /// the value of the piece taken (cheapest taker first) and queen promotions, then the two
  /// killer moves of this ply, then captures that give up the taker for less, then the rest by
  /// their history.
  void _orderMoves(int base, int end, int ttMove, int ply) {
    final sq = board.squares;
    final killer1 = _killers[2 * ply];
    final killer2 = _killers[2 * ply + 1];
    for (var i = base; i < end; i++) {
      final move = _moves[i];
      final from = move & 63;
      final to = (move >> 6) & 63;
      final victim = move & enPassantFlag != 0 ? pawn : sq[to] & 7;
      int score;
      if (move == ttMove) {
        score = 1 << 30;
      } else if (victim != empty || (move >> 12) & 7 == 4) {
        final rank = _givesUp(sq[from] & 7, victim, to) ? 1 << 21 : 1 << 24;
        score = rank + victim * 64 - (sq[from] & 7) + ((move >> 12) & 7) * 8;
      } else if (move == killer1) {
        score = (1 << 22) + 1;
      } else if (move == killer2) {
        score = 1 << 22;
      } else {
        score = _history[from << 6 | to];
      }
      _order[i] = score;
    }
  }

  /// Moves the best-scored move of `i ..< end` to `i` and returns it: a selection sort that
  /// stops as soon as a move cuts off.
  int _pickNext(int i, int end) {
    var bestAt = i;
    var bestScore = _order[i];
    for (var j = i + 1; j < end; j++) {
      if (_order[j] > bestScore) {
        bestScore = _order[j];
        bestAt = j;
      }
    }
    final move = _moves[bestAt];
    if (bestAt != i) {
      _moves[bestAt] = _moves[i];
      _order[bestAt] = _order[i];
      _moves[i] = move;
      _order[i] = bestScore;
    }
    return move;
  }

  void _rewardQuiet(int move, int ply, int depth) {
    if (_killers[2 * ply] != move) {
      _killers[2 * ply + 1] = _killers[2 * ply];
      _killers[2 * ply] = move;
    }
    final at = (move & 63) << 6 | (move >> 6) & 63;
    final value = _history[at] + depth * depth;
    _history[at] = value < (1 << 20) ? value : 1 << 20;
  }

  /// Mate scores are stored as distances from the node, not from the root, so an entry fits
  /// wherever the position comes up again.
  static int _toTable(int score, int ply) => score >= mateBound
      ? score + ply
      : score <= -mateBound
      ? score - ply
      : score;

  static int _fromTable(int score, int ply) => score >= mateBound
      ? score - ply
      : score <= -mateBound
      ? score + ply
      : score;
}

const _exact = 0;
const _lowerBound = 1;
const _upperBound = 2;

/// Mixed with the count of quiet plies into a position's key for the table near the fifty-move
/// limit.
const _quietTag = 0x50F1F7;

/// Mixed into a position's key for the table when scores depend on the last move's square:
/// one value per square, and one for no last move.
final Int64List _lastTags = Int64List.fromList([
  for (var s = -1; s < 64; s++) roll(0x1A57, s, 0),
]);
