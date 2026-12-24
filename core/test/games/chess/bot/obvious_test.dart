import 'package:plainsimplegames_core/games/chess/bot/bot.dart';
import 'package:test/test.dart';

import '../fixtures.dart';
import 'bot_fixtures.dart';

/// The moves the product owner called "instantly obvious" (docs/games/chess.md §8.2, §13): at
/// every level the bot takes a piece left plainly free, recaptures, gets out of check, and
/// never gives a piece to a pawn for nothing. Levels 1–7 overlook moves by the seed, so they
/// run many: 100, but 25 at levels 6 and 7, which overlook little and think longer. From level
/// 8 nothing is overlooked and a seed only tilts the taste, so one seed shows it (level 10
/// spends its whole budget on every move: about half a second).
void main() {
  const positions = [
    (
      name: 'takes the knight that just moved to a pawn',
      fen: 'r4rk1/ppp2ppp/3p4/4p3/8/5N2/PPP2PPP/R4RK1 w - - 0 15',
      moves: 'f3d4',
      expected: 'e5d4',
    ),
    (
      name: 'takes an undefended bishop two squares away',
      fen: '5rk1/pp4pp/8/3n4/8/4B3/PP4PP/2R3K1 w - - 0 20',
      moves: 'a2a3',
      expected: 'd5e3',
    ),
    (
      name: 'recaptures',
      fen: '5rk1/pp3ppp/3p4/4n3/8/5N2/PP3PPP/5RK1 w - - 0 20',
      moves: 'f3e5',
      expected: 'd6e5',
    ),
    (
      name: 'recaptures from across the board',
      fen: '1b4k1/5ppp/8/4n3/8/8/5PPP/4R1K1 w - - 0 20',
      moves: 'e1e5',
      expected: 'b8e5',
    ),
    (
      name: 'gets out of check by taking the checking knight',
      fen: '3r2k1/pp4pp/8/3N4/8/8/PP4PP/R5K1 w - - 0 20',
      moves: 'd5f6',
      expected: 'g7f6',
    ),
    (
      // Bc5, Nd5 and Ne5?? all stand where a pawn takes them; Nxe4 and exd4 win a pawn.
      name: 'gives no piece to a pawn',
      fen: 'r1bqkb1r/pppp1ppp/2n2n2/4p3/4P3/5N2/PPPP1PPP/RNBQKB1R w KQkq - 0 4',
      moves: 'd2d4',
      expected: null,
    ),
    (
      // Bg4, Bf5, Be6, Bxh3, Nxd5, Ng4 and Nc6 all give a piece to a pawn.
      name: 'gives no piece to a pawn, with many chances to',
      fen: 'rnbqkb1r/ppp2ppp/3p1n2/3Pp3/4P3/2N5/PPP2PPP/R1BQKBNR w KQkq - 0 5',
      moves: 'h2h3',
      expected: null,
    ),
  ];

  for (final p in positions) {
    test('${p.name}, at every level', () {
      final state = after(p.fen, p.moves);
      for (var level = 1; level <= 10; level++) {
        final seeds = level <= 5 ? 100 : (level <= 7 ? 25 : 1);
        for (var seed = 0; seed < seeds; seed++) {
          final move = botMove(state, level: level, seed: seed);
          final where = 'level $level, seed $seed: ${uciOf(move)}';
          expect(rules.isLegal(state, move), isTrue, reason: where);
          expect(givesPieceToPawn(state, move), isFalse, reason: where);
          if (p.expected != null) {
            expect(uciOf(move), p.expected, reason: where);
          }
        }
      }
    });
  }

  test('leaves no piece where a bigger one takes it with support', () {
    // Nxf5 wins a pawn, and the queen on h5 guards the knight there. But Black's queen takes
    // it all the same: after Qxf5 the bishop on c8 takes back.
    final state = after(
      'r1b1kbnr/pppqp1pp/8/3p1p1Q/3N4/4P3/PPPN1PPP/R1B1KB1R b KQ - 0 1',
      'e8d8',
    );
    for (var level = 1; level <= 10; level++) {
      for (var seed = 0; seed < (level <= 4 ? 100 : 1); seed++) {
        final move = botMove(state, level: level, seed: seed);
        expect(uciOf(move), isNot('d4f5'), reason: 'level $level, seed $seed');
      }
    }
  });

  // A mate in one that the blind spots could hide (a long rook move, a knight move, a queen
  // taking a defended pawn); from level 2 the bot always plays it (sheet §13).
  const mates = [
    (fen: '7k/5ppp/8/8/8/8/5PPP/R5K1 b - - 0 1', moves: 'h8g8', mate: 'a1a8'),
    (fen: '5r1k/6pp/8/6N1/8/8/6PP/7K b - - 0 1', moves: 'f8g8', mate: 'g5f7'),
    (
      fen: '6k1/p4ppp/8/8/6Q1/8/1B3PPP/6K1 b - - 0 1',
      moves: 'a7a6',
      mate: 'g4g7',
    ),
  ];
  for (final m in mates) {
    test('mates in one from level 2 up: ${m.mate}', () {
      final state = after(m.fen, m.moves);
      for (var level = 2; level <= 10; level++) {
        for (var seed = 0; seed < (level <= 7 ? 100 : 1); seed++) {
          expect(
            uciOf(botMove(state, level: level, seed: seed)),
            m.mate,
            reason: 'level $level, seed $seed',
          );
        }
      }
    });
  }
}
