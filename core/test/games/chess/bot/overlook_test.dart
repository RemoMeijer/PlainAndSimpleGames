import 'dart:typed_data';

import 'package:plainsimplegames_core/engine/rng.dart';
import 'package:plainsimplegames_core/games/chess/board.dart';
import 'package:plainsimplegames_core/games/chess/bot/bot.dart';
import 'package:plainsimplegames_core/games/chess/bot/levels.dart';
import 'package:plainsimplegames_core/games/chess/bot/search.dart';
import 'package:plainsimplegames_core/games/chess/bot/seed.dart';
import 'package:plainsimplegames_core/games/chess/pieces.dart';
import 'package:plainsimplegames_core/games/chess/state.dart';
import 'package:test/test.dart';

import '../fixtures.dart';

/// The blind spots (docs/games/chess.md §8.2): which moves a level sees in a position.
void main() {
  // The positions of random games from the perft positions, each with its last move.
  final states = <ChessState>[];
  final rng = Rng(149);
  for (final p in perftPositions) {
    for (var game = 0; game < 4; game++) {
      var s = fromFen(p.fen);
      for (var ply = 0; ply < 60; ply++) {
        final moves = rules.legalMoves(s);
        if (moves.isEmpty) break;
        s = rules.apply(s, moves[rng.nextInt(moves.length)]);
        if (rules.legalMoves(s).isNotEmpty) states.add(s);
      }
    }
  }

  Set<int> seen(ChessState s, int level, int seed) => {
    for (final m in Search(s, botLevel(level), BotSeed(seed)).rootMoves)
      m & moveCodeMask,
  };
  Set<int> legal(ChessState s) => {for (final m in rules.legalMoves(s)) m.code};

  test('sees legal moves only, at least one, and every one from level 8', () {
    for (final (i, s) in states.indexed) {
      final all = legal(s);
      for (var level = 1; level <= 10; level++) {
        final some = seen(s, level, i);
        expect(some, isNotEmpty);
        expect(all.containsAll(some), isTrue);
        if (level >= 8) expect(some.length, all.length);
      }
    }
  });

  test('sees every way out of check', () {
    final checks = states.where(rules.inCheck).toList();
    expect(checks.length, greaterThan(20));
    for (final (i, s) in checks.indexed) {
      for (var level = 1; level <= 7; level++) {
        expect(seen(s, level, i), legal(s), reason: 'level $level');
      }
    }
  });

  test(
    'always sees the piece that just moved being taken, and near free ones',
    () {
      var last = 0;
      var near = 0;
      for (final (i, s) in states.indexed) {
        final some = seen(s, 1, i);
        final board = s.toBoard();
        for (final m in rules.legalMoves(s)) {
          final victim = s.board[m.to];
          if (victim == empty) continue;
          if (m.to == s.lastMove!.to) {
            last++;
            expect(some, contains(m.code));
            continue;
          }
          final steps = [
            (fileOf(m.from) - fileOf(m.to)).abs(),
            (rankOf(m.from) - rankOf(m.to)).abs(),
          ];
          if (steps.any((d) => d > 2)) continue;
          // Free: no legal way to take back.
          board.make(m.code);
          final replies = Int32List(maxMoves);
          final n = board.generate(replies, 0);
          final free = !replies.take(n).any((r) => (r >> 6) & 63 == m.to);
          final attacked = board.isAttacked(
            m.to,
            byWhite: s.whiteToMove == false,
          );
          board.unmake();
          if (free && !attacked) {
            near++;
            expect(some, contains(m.code));
          }
        }
      }
      expect(last, greaterThan(50));
      expect(near, greaterThan(50));
    },
  );

  test('overlooks less the higher the level', () {
    final shares = [
      for (var level = 1; level <= 8; level++)
        () {
          var missed = 0;
          var all = 0;
          for (final (i, s) in states.indexed) {
            all += legal(s).length;
            missed += legal(s).length - seen(s, level, i).length;
          }
          return missed / all;
        }(),
    ];
    for (var i = 1; i < shares.length; i++) {
      expect(shares[i], lessThan(shares[i - 1]), reason: 'level ${i + 1}');
    }
    expect(shares.first, greaterThan(0.3));
    expect(shares.last, 0);
  });

  test('a side that overlooks all its moves looks again', () {
    // A bare king in the corner, far from the last move: on many seeds Black sees none of its
    // three moves, at the root or inside White's search.
    final white = fromFen('k7/8/8/8/8/8/6PP/6K1 w - - 0 1');
    final black = play(white, 'h2h3');
    for (var seed = 0; seed < 200; seed++) {
      final move = botMove(black, level: 1, seed: seed);
      expect(rules.isLegal(black, move), isTrue, reason: 'seed $seed');
      final thought = botThink(white, level: 2, seed: seed);
      expect(thought.score.abs(), lessThan(mateBound), reason: 'seed $seed');
    }
  });
}
