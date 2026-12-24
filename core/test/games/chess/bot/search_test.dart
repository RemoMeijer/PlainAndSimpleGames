import 'package:plainsimplegames_core/engine/rng.dart';
import 'package:plainsimplegames_core/games/chess/board.dart';
import 'package:plainsimplegames_core/games/chess/bot/bot.dart';
import 'package:plainsimplegames_core/games/chess/bot/levels.dart';
import 'package:plainsimplegames_core/games/chess/bot/search.dart';
import 'package:plainsimplegames_core/games/chess/bot/seed.dart';
import 'package:plainsimplegames_core/games/chess/fen.dart';
import 'package:plainsimplegames_core/games/chess/move.dart';
import 'package:plainsimplegames_core/games/chess/pieces.dart';
import 'package:plainsimplegames_core/games/chess/state.dart';
import 'package:test/test.dart';

import '../fixtures.dart';
import 'bot_fixtures.dart';

/// The bot's search and what it picks from it (docs/games/chess.md §8.3, §8.4).
void main() {
  Search searchOf(ChessState s, int level, [int seed = 1]) =>
      Search(s, botLevel(level), BotSeed(seed));

  /// Every root move's true score at [depth], by move code.
  Map<int, int> trueScores(ChessState s, int level, int seed, int depth) => {
    for (final r in searchOf(s, level, seed).fullWindowScores(depth))
      r.move & moveCodeMask: r.score,
  };

  // Quiet positions with several good moves, light enough to search every move in full.
  const quiet = [
    '2q3k1/p4p1p/1p4p1/3r4/3P4/P3Q1P1/1P3P1P/4R1K1 w - - 0 25',
    '8/pp3k2/2p1n1p1/5p2/3P1P2/2P1B1P1/PP3K2/8 b - - 0 35',
    '8/5pk1/6p1/3R4/7P/6P1/r4PK1/8 w - - 0 40',
    // Close to the fifty-move draw: the same position is worth less the later it comes.
    '8/8/3nk3/8/3R4/3B4/3K4/6r1 w - - 93 90',
  ];

  group('near-best picks', () {
    for (var level = 5; level <= 8; level++) {
      test('level $level plays within its margin of the best', () {
        final margin = botLevel(level).margin;
        var other = 0;
        for (final fen in quiet) {
          final state = fromFen(fen);
          for (
            var seed = 0;
            seed < const {5: 12, 6: 6, 7: 6, 8: 2}[level]!;
            seed++
          ) {
            final thought = botThink(state, level: level, seed: seed);
            final scores = trueScores(state, level, seed, thought.depth);
            final best = scores.values.reduce((a, b) => a > b ? a : b);
            final where = '$fen, seed $seed: ${uciOf(thought.move)}';
            expect(thought.score, best, reason: where);
            final played = scores[thought.move.code]!;
            expect(played, greaterThanOrEqualTo(best - margin), reason: where);
            if (played < best) other++;
            // What it says of each root move is true too: the score, or at least a bound.
            for (final r in thought.scores) {
              final truth = scores[r.move & moveCodeMask]!;
              expect(
                truth,
                r.exact ? r.score : lessThanOrEqualTo(r.score),
                reason: '$where, root move ${r.move & moveCodeMask}',
              );
            }
          }
        }
        expect(other, isPositive, reason: 'it is not always the very best');
      });
    }

    test('never when there is a mate: levels 5–9 play the shortest', () {
      // Mate at once, and many slower mates that a margin would let in.
      final state = fromFen('7k/8/6K1/8/8/8/2Q5/1R6 w - - 0 1');
      for (var level = 5; level <= 9; level++) {
        for (var seed = 0; seed < 20; seed++) {
          final move = botMove(state, level: level, seed: seed);
          final board = state.toBoard()..make(move.code);
          expect(isMate(board), isTrue, reason: 'level $level, seed $seed');
        }
      }
    });
  });

  test('levels 9 and 10 play the best move they found', () {
    for (final level in [9, 10]) {
      for (final (seed, fen) in quiet.skip(1).indexed) {
        final state = fromFen(fen);
        final search = searchOf(state, level, seed)..run();
        final move = botMove(state, level: level, seed: seed);
        final where = 'level $level, $fen';
        expect(move.code, search.bestMove & moveCodeMask, reason: where);
      }
    }
  });

  test('a mate is announced at its true distance', () {
    // King and two rooks or king and queen against king, many positions with a mate in three:
    // the same positions come up again at other depths, where a mate is nearer or further.
    final rng = Rng(3);
    var checked = 0;
    while (checked < 40) {
      final squares = List.filled(64, empty);
      final pieces = checked.isEven ? [king, rook, rook] : [king, queen];
      for (final p in [...pieces, black | king]) {
        var at = rng.nextInt(64);
        while (squares[at] != empty) {
          at = rng.nextInt(64);
        }
        squares[at] = p;
      }
      final board = Board(
        squares,
        whiteToMove: true,
        castling: 0,
        enPassant: -1,
        quiet: 0,
      );
      if (board.isAttacked(squares.indexOf(black | king), byWhite: true) ||
          board.isAttacked(squares.indexOf(king), byWhite: false) ||
          !matesWithin(board, 3) ||
          matesWithin(board, 2)) {
        continue;
      }
      checked++;
      final state = ChessState.of(board, human: null);
      for (final level in [9, 10]) {
        final thought = botThink(state, level: level, seed: checked);
        expect(
          mateScore - thought.score,
          5,
          reason: 'level $level, ${fenOf(board)}',
        );
      }
    }
  });

  group('draws', () {
    test('a mate on the hundredth quiet ply is a mate, not a draw', () {
      final state = fromFen('6k1/5ppp/8/8/8/8/5PPP/R5K1 w - - 99 80');
      for (var level = 2; level <= 10; level++) {
        final move = botMove(state, level: level, seed: 1);
        expect(uciOf(move), 'a1a8', reason: 'level $level');
      }
    });

    test('going back to a position of the game counts as a draw', () {
      // White, a rook up, has shuffled: Rb1 again would repeat.
      final state = after(
        '6k1/5ppp/8/8/8/8/5PPP/R5K1 w - - 0 30',
        'a1b1 g8h8 b1a1 h8g8',
      );
      for (var level = 8; level <= 9; level++) {
        final scores = trueScores(state, level, 1, 3);
        expect(scores[uci('a1b1').code], 0);
        expect(scores[uci('a1c1').code], greaterThan(300));
      }
      for (final level in [8, 9, 10]) {
        final move = botMove(state, level: level, seed: 1);
        expect(uciOf(move), isNot('a1b1'), reason: 'level $level');
      }
    });

    test('level 10 saves a lost game by perpetual check', () {
      // Black is a rook up and threatens mate. Qe8+ Kh7 Qh5+ Kg8 goes round for ever, without
      // ever coming back to this position itself.
      final state = fromFen('6k1/6p1/8/8/8/8/rq4PP/4Q2K w - - 0 1');
      final thought = botThink(state, level: 10, seed: 1);
      expect(uciOf(thought.move), 'e1e8');
      expect(thought.score, 0);
    });
  });

  group('budget', () {
    // White's queen on d5 can be taken by the c6 pawn, one of 30 moves.
    const hanging =
        'rnbqkb1r/pp2pppp/2p2n2/3Q4/4P3/8/PPPP1PPP/RNB1KBNR b KQkq - 0 4';

    test('cut before the first ply is done, it takes the queen', () {
      final state = fromFen(hanging);
      for (var level = 1; level <= 10; level++) {
        for (final budget in [0, 1, 5, 20]) {
          final search = searchOf(state, level)
            ..budget = budget
            ..run();
          final where = 'level $level, budget $budget';
          expect(search.depth, 0, reason: where);
          expect(
            search.bestMove & 0xFC0,
            uci('c6d5').code & 0xFC0,
            reason: where,
          );
        }
      }
    });

    test('cut during the first ply, it plays the best move so far', () {
      // Rxc6 (the biggest prize, looked at first) only trades rooks; bxa5 wins a knight.
      final state = fromFen('6k1/1p3ppp/2r5/n7/1P6/4B2P/5PP1/2R3K1 w - - 0 30');
      for (final level in [5, 8, 10]) {
        final moves = <String>[];
        for (var budget = 0; ; budget++) {
          final search = searchOf(state, level)
            ..budget = budget
            ..run();
          if (search.depth > 0) break;
          moves.add(uciOf(ChessMove.decode(search.bestMove & moveCodeMask)!));
        }
        expect(moves.first, 'c1c6', reason: 'level $level');
        expect(moves.last, 'b4a5', reason: 'level $level');
      }
    });

    test('cut later, it keeps the last finished depth', () {
      final state = fromFen(quiet.first);
      final depths = <int>{};
      for (var budget = 200; budget < 60000; budget *= 2) {
        final search = searchOf(state, 8)
          ..budget = budget
          ..run();
        if (search.depth == 0) continue;
        depths.add(search.depth);
        final truth = trueScores(state, 8, 1, search.depth);
        final best = truth.values.reduce((a, b) => a > b ? a : b);
        expect(search.bestScore, best, reason: 'budget $budget');
        expect(truth[search.bestMove & moveCodeMask], best);
        expect(search.board.key, state.key, reason: 'the board is back');
        expect(search.board.squares, state.board);
      }
      expect(depths.length, greaterThan(2));
    });

    test(
      'on a board full of queens every level still takes a queen or a rook',
      () {
        final state = fromFen(
          'q2k2q1/2nqn2b/1n1P1n1b/2rnr2Q/1NQ1QN1Q/3Q3B/2RQR2B/Q2K2Q1 w - - 0 1',
        );
        for (var level = 1; level <= 10; level++) {
          // Levels 5–7 can't finish even the first ply here: they play the best move so far.
          final move = botMove(state, level: level, seed: 1);
          final taken = state.board[move.to] & 7;
          expect(taken, anyOf(queen, rook), reason: 'level $level');
        }
      },
    );
  });

  group('the same game again', () {
    // An endgame where many moves are about as good.
    final state = fromFen(quiet[1]);

    test('same state, level and seed: same move, same thinking', () {
      for (var level = 1; level <= 10; level++) {
        final a = botThink(state, level: level, seed: 7);
        final b = botThink(state, level: level, seed: 7);
        expect(b.move, a.move, reason: 'level $level');
        expect((b.nodes, b.score, b.depth), (a.nodes, a.score, a.depth));
        expect(b.scores, a.scores, reason: 'level $level');
      }
    });

    test('other seeds play it differently', () {
      for (var level = 1; level <= 9; level++) {
        final moves = {
          for (var seed = 0; seed < 12; seed++)
            uciOf(botMove(state, level: level, seed: seed)),
        };
        expect(moves.length, greaterThan(1), reason: 'level $level');
      }
    });
  });
}
