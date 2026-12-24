import 'package:plainsimplegames_core/games/chess/board.dart';
import 'package:plainsimplegames_core/games/chess/bot/bot.dart';
import 'package:plainsimplegames_core/games/chess/bot/levels.dart';
import 'package:plainsimplegames_core/games/chess/bot/search.dart';
import 'package:plainsimplegames_core/games/chess/bot/seed.dart';
import 'package:test/test.dart';

import '../fixtures.dart';
import 'bot_fixtures.dart';

/// What the strongest level finds and what the weakest misses (docs/games/chess.md §13).
void main() {
  group('level 10', () {
    // Each first move is checked by trying every reply (forcesMateInTwo), so any mate in two
    // the bot finds counts, not just the one written here.
    const mates = [
      (
        name: 'the doubled rooks on the back rank',
        fen: 'r5k1/5ppp/8/8/8/p7/3R1PPP/3R2K1 b - - 0 1',
        moves: 'a3a2',
      ),
      (
        name: 'the queen given on g8 for a smothered mate',
        fen: '5r1k/p3N1pp/8/3Q2N1/8/8/5PPP/6K1 b - - 0 1',
        moves: 'a7a6',
      ),
      (
        name: 'king and rook, with a quiet first move',
        fen: '7k/8/5K2/8/8/8/8/R7 b - - 0 1',
        moves: 'h8g8',
      ),
    ];
    for (final m in mates) {
      test('mates in two: ${m.name}', () {
        final state = after(m.fen, m.moves);
        final move = botMove(state, level: 10, seed: 1);
        expect(forcesMateInTwo(state, move), isTrue, reason: uciOf(move));
      });
    }

    const tactics = [
      (
        name: 'forks king and queen with the knight',
        fen: '3q3k/pp4pp/8/4N3/8/8/PP3PPP/6K1 b - - 0 1',
        moves: 'a7a6',
        expected: 'e5f7',
      ),
      (
        name: 'forks two knights with a pawn',
        fen: '6k1/5ppp/2n1n3/8/3P4/8/5PPP/6K1 b - - 0 1',
        moves: 'g8f8',
        expected: 'd4d5',
      ),
      (
        name: 'pins the queen to the king',
        fen: '7k/6pp/4q3/8/8/1P6/5PPP/5BK1 b - - 0 1',
        moves: 'h8g8',
        expected: 'f1c4',
      ),
    ];
    for (final t in tactics) {
      test(t.name, () {
        final state = after(t.fen, t.moves);
        expect(uciOf(botMove(state, level: 10, seed: 1)), t.expected);
      });
    }
  });

  // Black's knight on e5 shields the rook on h8 from White's bishop on b2. Taking the pawn on
  // c4 is free by what level 1 sees (one ply, and only the exchange on c4), but opens the
  // long diagonal: Bxh8. A test of the blind spots, not a quota (sheet §13).
  const threat = '7r/pk6/3p4/4n3/2P5/8/1B3PPP/7K w - - 0 1';

  test('level 1 falls for a long-range bishop threat', () {
    final state = after(threat, 'h1g1');
    var fell = 0;
    for (var seed = 0; seed < 100; seed++) {
      final move = botMove(state, level: 1, seed: seed);
      expect(rules.isLegal(state, move), isTrue);
      if (uciOf(move) == 'e5c4') fell++;
    }
    expect(fell, isPositive);
  });

  test(
    'level 1 takes a free rook across the board in some games, not in all',
    () {
      final state = after('1k5r/p7/3p4/8/8/P7/1B3PPP/6K1 b - - 0 1', 'b8b7');
      var took = 0;
      for (var seed = 0; seed < 100; seed++) {
        if (uciOf(botMove(state, level: 1, seed: seed)) == 'b2h8') took++;
      }
      expect(took, inExclusiveRange(0, 100));
    },
  );

  // These levels look at White's answer, so they lose the rook only when they overlook Bxh8:
  // the blind spots work on the player's moves too (§8.2).
  test('levels 2 and 3 see the threat in some games and overlook it in others', () {
    final state = after(threat, 'h1g1');
    for (final level in [2, 3]) {
      var seen = 0;
      var fell = 0;
      for (var seed = 0; seed < 200; seed++) {
        final search = Search(state, botLevel(level), BotSeed(seed))..run();
        // Only the games where it sees the capture on c4 at all tell anything.
        final taking = search.rootMoves.any(
          (m) => m & moveCodeMask == uci('e5c4').code,
        );
        if (!taking) continue;
        if (search.bestMove & moveCodeMask == uci('e5c4').code) fell++;
        seen++;
      }
      expect(fell, inExclusiveRange(0, seen), reason: 'level $level');
    }
  });

  test('levels 8–10 never fall for it', () {
    final state = after(threat, 'h1g1');
    for (var level = 8; level <= 10; level++) {
      final move = uciOf(botMove(state, level: level, seed: 3));
      expect(move, isNot('e5c4'), reason: 'level $level');
    }
  });
}
