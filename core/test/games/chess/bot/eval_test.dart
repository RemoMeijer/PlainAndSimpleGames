import 'dart:typed_data';

import 'package:plainsimplegames_core/engine/rng.dart';
import 'package:plainsimplegames_core/games/chess/board.dart';
import 'package:plainsimplegames_core/games/chess/bot/eval.dart';
import 'package:plainsimplegames_core/games/chess/bot/levels.dart';
import 'package:plainsimplegames_core/games/chess/bot/seed.dart';
import 'package:plainsimplegames_core/games/chess/bot/weights.dart';
import 'package:plainsimplegames_core/games/chess/fen.dart';
import 'package:plainsimplegames_core/games/chess/pieces.dart';
import 'package:test/test.dart';

import '../fixtures.dart';

/// The bot's evaluation (docs/games/chess.md §8.5).
void main() {
  // Every position of 40 random games, 160 plies each at most: openings, wild middlegames and
  // bare endings, more than 5,000 of them.
  final positions = _randomPositions(games: 40, plies: 160);

  Evaluator plain() => Evaluator(botLevels.last, Taste.none, botIsWhite: true);

  // The tuner fits the weights to these counts, so they must be the evaluation, not nearly.
  test('trace times the weights is the evaluation', () {
    final evaluator = plain();
    final seen = Int32List(evalFeatureCount);
    for (final board in positions) {
      final t = trace(board);
      var mg = 0;
      var eg = 0;
      for (var i = 0; i < evalFeatureCount; i++) {
        if (t.counts[i] != 0) seen[i]++;
        mg += evalWeights[i] * t.counts[i];
        eg += evalWeights[evalFeatureCount + i] * t.counts[i];
      }
      final white =
          t.material + (mg * t.phase + eg * (maxPhase - t.phase)) ~/ maxPhase;
      expect(
        evaluator.evaluate(board),
        board.whiteToMove ? white : -white,
        reason: fenOf(board),
      );
    }
    // The games reach every feature but pawns on their first and last rank.
    final never = [
      for (var i = 0; i < evalFeatureCount; i++)
        if (seen[i] == 0) i,
    ];
    expect(never, [
      for (var i = 0; i < 8; i++) i,
      for (var i = 56; i < 64; i++) i,
    ]);
  });

  test('judges a position and its mirror image alike', () {
    final evaluator = plain();
    for (final board in positions) {
      expect(
        evaluator.evaluate(_mirrored(board)),
        evaluator.evaluate(board),
        reason: fenOf(board),
      );
    }
  });

  test(
    'a queen more is worth a queen at every level, noise and taste included',
    () {
      // The same quiet position with and without Black's queen on d8.
      const withQueen =
          'r1bqkbnr/pppp1ppp/2n5/4p3/4P3/5N2/PPPP1PPP/RNBQKB1R w KQkq - 2 3';
      final both = boardFromFen(withQueen);
      final without = boardFromFen(withQueen.replaceFirst('bqkb', 'b1kb'));
      for (final level in botLevels) {
        for (var seed = 0; seed < 50; seed++) {
          final s = BotSeed(seed);
          final e = Evaluator(
            level,
            s.taste,
            botIsWhite: seed.isEven,
            noiseSalt: s.noiseSalt,
          );
          expect(
            e.evaluate(without) - e.evaluate(both),
            closeTo(pieceValues[queen], 100),
            reason: 'level ${level.level}, seed $seed',
          );
        }
      }
    },
  );
}

List<Board> _randomPositions({required int games, required int plies}) {
  final positions = <Board>[];
  final moves = Int32List(maxMoves);
  final rng = Rng(149);
  for (var game = 0; game < games; game++) {
    final board = boardFromFen(
      perftPositions[game % perftPositions.length].fen,
    );
    for (var ply = 0; ply < plies; ply++) {
      final n = board.generate(moves, 0);
      if (n == 0) break;
      board.make(moves[rng.nextInt(n)]);
      positions.add(boardFromFen(fenOf(board)));
    }
  }
  return positions;
}

/// [board] with the colours swapped and the ranks turned over.
Board _mirrored(Board board) => Board(
  [
    for (var s = 0; s < 64; s++)
      if (board.squares[s ^ 56] case final p) p == empty ? empty : p ^ black,
  ],
  whiteToMove: !board.whiteToMove,
  castling: 0,
  enPassant: -1,
  quiet: board.quiet,
);
