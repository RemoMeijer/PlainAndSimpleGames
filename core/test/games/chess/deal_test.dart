import 'package:plainsimplegames_core/engine/rng.dart';
import 'package:plainsimplegames_core/games/chess/book.dart';
import 'package:plainsimplegames_core/games/chess/bot/levels.dart';
import 'package:plainsimplegames_core/games/chess/bot/opening.dart';
import 'package:plainsimplegames_core/games/chess/bot/seed.dart';
import 'package:plainsimplegames_core/games/chess/deal.dart';
import 'package:plainsimplegames_core/games/chess/fen.dart';
import 'package:plainsimplegames_core/games/chess/options.dart';
import 'package:test/test.dart';

import 'fixtures.dart';

ChessOptions _bot(ChessSidePick side, {int level = 3}) =>
    ChessOptions(opponent: ChessOpponent.bot, level: level, side: side);

/// Frozen: these freeze the deal's draw order (sheet §4), the `Rng` use and, for the bot as
/// White, the book's answer, which depends on the level: one table per level band. A saved
/// game keeps its own deal, so a change here breaks no save, but it must be on purpose (a new
/// book changes the Black rows).
const _white = {
  0: {'side': 'white', 'bot': 1203932051},
  1: {'side': 'white', 'bot': 2607537577},
  7: {'side': 'white', 'bot': 2757016003},
  42: {'side': 'white', 'bot': 2707161783},
  4294967295: {'side': 'white', 'bot': 406254218},
};

const _vectors = {
  1: {
    ChessSidePick.white: _white,
    ChessSidePick.black: {
      0: {'side': 'black', 'bot': 1203932051, 'first': 1422},
      1: {'side': 'black', 'bot': 2607537577, 'first': 1804},
      7: {'side': 'black', 'bot': 2757016003, 'first': 1350},
      42: {'side': 'black', 'bot': 2707161783, 'first': 1739},
      4294967295: {'side': 'black', 'bot': 406254218, 'first': 1674},
    },
    ChessSidePick.random: {
      0: {'side': 'black', 'bot': 3113183783, 'first': 1153},
      1: {'side': 'black', 'bot': 204602440, 'first': 1422},
      7: {'side': 'black', 'bot': 1815248828, 'first': 1227},
      42: {'side': 'black', 'bot': 2068313097, 'first': 1804},
      4294967295: {'side': 'white', 'bot': 1097992594},
    },
  },
  5: {
    ChessSidePick.white: _white,
    ChessSidePick.black: {
      0: {'side': 'black', 'bot': 1203932051, 'first': 1422},
      1: {'side': 'black', 'bot': 2607537577, 'first': 1739},
      7: {'side': 'black', 'bot': 2757016003, 'first': 1350},
      42: {'side': 'black', 'bot': 2707161783, 'first': 1739},
      4294967295: {'side': 'black', 'bot': 406254218, 'first': 1674},
    },
    ChessSidePick.random: {
      0: {'side': 'black', 'bot': 3113183783, 'first': 1804},
      1: {'side': 'black', 'bot': 204602440, 'first': 1739},
      7: {'side': 'black', 'bot': 1815248828, 'first': 1227},
      42: {'side': 'black', 'bot': 2068313097, 'first': 1804},
      4294967295: {'side': 'white', 'bot': 1097992594},
    },
  },
  10: {
    ChessSidePick.white: _white,
    ChessSidePick.black: {
      0: {'side': 'black', 'bot': 1203932051, 'first': 1804},
      1: {'side': 'black', 'bot': 2607537577, 'first': 1739},
      7: {'side': 'black', 'bot': 2757016003, 'first': 1350},
      42: {'side': 'black', 'bot': 2707161783, 'first': 1739},
      4294967295: {'side': 'black', 'bot': 406254218, 'first': 1804},
    },
    ChessSidePick.random: {
      0: {'side': 'black', 'bot': 3113183783, 'first': 1804},
      1: {'side': 'black', 'bot': 204602440, 'first': 1739},
      7: {'side': 'black', 'bot': 1815248828, 'first': 1804},
      42: {'side': 'black', 'bot': 2068313097, 'first': 1804},
      4294967295: {'side': 'white', 'bot': 1097992594},
    },
  },
};

void main() {
  test(
    'deal vectors: fixed seeds give frozen deals per side and level band',
    () {
      for (final MapEntry(key: level, value: bySide) in _vectors.entries) {
        for (final MapEntry(key: side, value: bySeed) in bySide.entries) {
          for (final MapEntry(key: seed, value: frozen) in bySeed.entries) {
            expect(
              rules.encodeDeal(rules.deal(_bot(side, level: level), seed)),
              frozen,
              reason: '${side.name} level $level seed $seed',
            );
          }
        }
      }
    },
  );

  test(
    'the draws: side only for Random, then the bot seed, then its first move',
    () {
      for (final seed in [3, 99, 123456789]) {
        final rng = Rng(seed);
        final side = ChessSide.values[rng.nextInt(2)];
        final deal = rules.deal(_bot(ChessSidePick.random), seed);
        expect(deal.side, side);
        expect(deal.bot, rng.nextUint32());
        if (side == ChessSide.black) {
          final state = fromFen(startFen, human: ChessSide.black);
          expect(
            deal.first,
            bookMove(state, botLevel(3), BotSeed(deal.bot), chessBook) ??
                openingMove(rng),
          );
        }
        expect(
          rules.deal(_bot(ChessSidePick.white), seed).bot,
          Rng(seed).nextUint32(),
        );
      }
    },
  );

  test(
    'out of the book the bot opens with one of the eight moves of sheet §8.6, '
    'each of them',
    () {
      final seen = {
        for (var seed = 0; seed < 200; seed++) openingMove(Rng(seed)).code,
      };
      expect(seen, {
        for (final m in 'e2e4 d2d4 c2c4 g1f3 e2e3 d2d3 b1c3 g2g3'.split(' '))
          uci(m).code,
      });
    },
  );

  test('two players get the empty deal, JSON {}', () {
    for (final seed in [0, 1, 4294967295]) {
      final deal = rules.deal(twoPlayers, seed);
      expect(rules.encodeDeal(deal), <String, Object?>{});
      expect(deal.side, isNull);
    }
  });

  test('the deal JSON round trips', () {
    for (final side in ChessSidePick.values) {
      for (final seed in [0, 7]) {
        final json = rules.encodeDeal(rules.deal(_bot(side), seed));
        expect(rules.encodeDeal(rules.decodeDeal(json)), json);
      }
    }
    expect(
      rules.encodeDeal(rules.decodeDeal(<String, Object?>{})),
      <String, Object?>{},
    );
  });

  test('decodeDeal accepts only the three shapes of sheet §4', () {
    for (final json in <Object?>[
      null,
      <Object?>[],
      'white',
      {'side': 'white'},
      {'side': 'white', 'bot': -1},
      {'side': 'white', 'bot': 1 << 32},
      {'side': 'white', 'bot': 1.0},
      {'side': 'white', 'bot': 1, 'first': 1804},
      {'side': 'black', 'bot': 1},
      {'side': 'black', 'bot': 1, 'first': 1 << 15},
      {'side': 'black', 'bot': 1, 'first': 12 | 12 << 6},
      {'side': 'black', 'bot': 1, 'first': '1804'},
      {'side': 'random', 'bot': 1},
      {'side': 'black', 'bot': 1, 'first': 1804, 'extra': 0},
      {'bot': 1},
    ]) {
      expect(
        () => rules.decodeDeal(json),
        throwsFormatException,
        reason: '$json',
      );
    }
  });

  group('start', () {
    test('two players: the start position, White to move, nobody human', () {
      final s = rules.start(twoPlayers, rules.deal(twoPlayers, 0));
      expect(fenOf(s.toBoard()), startFen);
      expect(s.human, isNull);
      expect(s.history.previous, isNull);
    });

    test('the bot as White has played its first move', () {
      final options = _bot(ChessSidePick.black);
      final deal = rules.decodeDeal({'side': 'black', 'bot': 5, 'first': 1804});
      final s = rules.start(options, deal);
      expect(
        fenOf(s.toBoard()),
        'rnbqkbnr/pppppppp/8/8/4P3/8/PPPP1PPP/RNBQKBNR b KQkq - 0 1',
      );
      expect(s.human, ChessSide.black);
    });

    test('a deal that does not fit its options is a FormatException', () {
      final whiteDeal = rules.decodeDeal({'side': 'white', 'bot': 5});
      final blackDeal = rules.decodeDeal({
        'side': 'black',
        'bot': 5,
        'first': 1804,
      });
      for (final (options, deal) in [
        (_bot(ChessSidePick.white), ChessDeal.twoPlayers),
        (twoPlayers, whiteDeal),
        (_bot(ChessSidePick.white), blackDeal),
        (_bot(ChessSidePick.black), whiteDeal),
        // e2–e5 and e7–e5 are valid codes but no legal first move for White.
        (
          _bot(ChessSidePick.black),
          rules.decodeDeal({
            'side': 'black',
            'bot': 5,
            'first': uci('e2e5').code,
          }),
        ),
        (
          _bot(ChessSidePick.random),
          rules.decodeDeal({
            'side': 'black',
            'bot': 5,
            'first': uci('e7e5').code,
          }),
        ),
      ]) {
        expect(() => rules.start(options, deal), throwsFormatException);
      }
      // Random takes either side.
      expect(
        rules.start(_bot(ChessSidePick.random), whiteDeal).human,
        ChessSide.white,
      );
      expect(
        rules.start(_bot(ChessSidePick.random), blackDeal).human,
        ChessSide.black,
      );
    });
  });
}
