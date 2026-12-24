import 'package:plainsimplegames_core/engine/rules.dart';
import 'package:plainsimplegames_core/games/chess/options.dart';
import 'package:plainsimplegames_core/games/chess/rules.dart';
import 'package:test/test.dart';

import 'fixtures.dart';

ChessEnd? _end(String fen) => rules.ending(fromFen(fen));

const _foolsMate =
    'rnb1kbnr/pppp1ppp/8/4p3/6Pq/5P2/PPPPP2P/RNBQKBNR w KQkq - 1 3';
const _stalemate = '7k/5Q2/6K1/8/8/8/8/8 b - - 0 1';

void main() {
  group('checkmate and stalemate (§6)', () {
    test('mate, and its near miss: a piece may still block', () {
      expect(_end(_foolsMate), ChessEnd.checkmate);
      // The same attack with the g-pawn on g3: not mate, the pawn still blocks on g4.
      expect(
        _end('rnb1kbnr/pppp1ppp/8/4p3/7q/5PP1/PPPPP2P/RNBQKBNR w KQkq - 1 3'),
        isNull,
      );
      // Back-rank mate and its near miss with an escape square.
      expect(_end('6k1/5ppp/8/8/8/8/8/R5K1 b - - 0 1'), isNull);
      expect(_end('R5k1/5ppp/8/8/8/8/8/6K1 b - - 0 1'), ChessEnd.checkmate);
      expect(_end('R5k1/5pp1/8/8/8/8/8/6K1 b - - 0 1'), isNull);
    });

    test('stalemate, and its near miss: one legal move left', () {
      expect(_end(_stalemate), ChessEnd.stalemate);
      expect(_end('7k/8/8/5Q2/8/8/8/K7 b - - 0 1'), isNull);
    });

    test('a stalemate is not a mate: the king is not in check', () {
      expect(rules.inCheck(fromFen(_stalemate)), isFalse);
      expect(rules.inCheck(fromFen(_foolsMate)), isTrue);
    });
  });

  group('outcome by who is mated', () {
    test(
      'against the bot: lost when the player is mated, won when the bot is',
      () {
        // White to move is mated.
        expect(
          rules.outcome(fromFen(_foolsMate, human: ChessSide.white)),
          Outcome.lost,
        );
        expect(
          rules.outcome(fromFen(_foolsMate, human: ChessSide.black)),
          Outcome.won,
        );
      },
    );

    test('two players: won for either side, drawn for every other end', () {
      expect(rules.outcome(fromFen(_foolsMate)), Outcome.won);
      expect(
        rules.outcome(fromFen('R5k1/5ppp/8/8/8/8/8/6K1 b - - 0 1')),
        Outcome.won,
      );
      expect(rules.outcome(fromFen(_stalemate)), Outcome.drawn);
      expect(
        rules.outcome(fromFen(_stalemate, human: ChessSide.white)),
        Outcome.drawn,
      );
    });

    test('a game in progress is playing', () {
      expect(
        rules.outcome(fromFen('4k3/8/8/8/8/8/8/R3K3 w - - 0 1')),
        Outcome.playing,
      );
    });
  });

  group('the third repetition (§6)', () {
    const shuffle = 'g1f3 g8f6 f3g1 f6g8';

    test('ends the game the third time, not the second', () {
      final start = rules.start(twoPlayers, rules.deal(twoPlayers, 0));
      final once = playAll(start, shuffle);
      expect(once.history.repetitions, 1);
      expect(rules.ending(once), isNull);
      expect(rules.ending(playAll(once, 'g1f3 g8f6 f3g1')), isNull);
      final twice = playAll(once, shuffle);
      expect(twice.history.repetitions, 2);
      expect(rules.ending(twice), ChessEnd.repetition);
      expect(rules.outcome(twice), Outcome.drawn);
    });

    test('the same board with the other side to move is another position', () {
      const board = '4k3/8/8/8/8/8/8/R3K3';
      final white = fromFen('$board w - - 0 1');
      expect(white.key, isNot(fromFen('$board b - - 0 1').key));
    });

    test('a lost castling right makes the position another one', () {
      // The rooks go out and back: the board of ply 0 comes three times, with other rights.
      final start = fromFen('r3k3/8/8/8/8/8/8/4K2R w K - 0 1');
      const cycle = 'h1h2 a8a7 h2h1 a7a8';
      final twice = playAll(start, '$cycle $cycle');
      expect(rules.ending(twice), isNull, reason: 'the first one had K');
      expect(twice.castling, 0);
      expect(rules.ending(playAll(twice, 'h1h2')), ChessEnd.repetition);
    });

    test('an en-passant square makes the position another one', () {
      final start = play(fromFen('4k3/4p3/8/3P4/8/8/8/4K3 b - - 0 1'), 'e7e5');
      expect(start.enPassant, isNot(-1));
      const cycle = 'e1e2 e8d8 e2e1 d8e8';
      final twice = playAll(start, '$cycle $cycle');
      expect(rules.ending(twice), isNull, reason: 'the first one had e6');
      expect(rules.ending(playAll(twice, 'e1e2')), ChessEnd.repetition);
    });

    test('a capture starts the count over', () {
      final start = playAll(
        fromFen('r3k3/8/8/8/8/8/8/R3K3 w - - 0 1'),
        'e1e2 e8e7',
      );
      expect(start.history.previous, isNotNull);
      expect(play(start, 'a1a8').history.previous, isNull);
    });
  });

  group('fifty moves (§6)', () {
    test('100 quiet plies end the game, 99 do not', () {
      expect(_end('4k3/8/8/8/8/8/8/R3K3 w - - 99 80'), isNull);
      expect(_end('4k3/8/8/8/8/8/8/R3K3 w - - 100 80'), ChessEnd.fiftyMoves);
      final s = play(fromFen('4k3/8/8/8/8/8/8/R3K3 w - - 99 80'), 'e1e2');
      expect(rules.ending(s), ChessEnd.fiftyMoves);
      expect(rules.outcome(s), Outcome.drawn);
    });

    test('a capture or a pawn move starts the clock over', () {
      final capture = play(
        fromFen('r3k3/8/8/8/8/8/8/R3K3 w - - 99 80'),
        'a1a8',
      );
      expect(capture.quiet, 0);
      expect(rules.ending(capture), isNull);
      final push = play(fromFen('4k3/8/8/8/8/8/P7/4K3 w - - 99 80'), 'a2a3');
      expect(push.quiet, 0);
      expect(rules.ending(push), isNull);
    });
  });

  group('not enough pieces (§6)', () {
    test('king against king, and one knight or bishop', () {
      for (final pieces in const [
        '4k3/8/8/8/8/8/8/4K3',
        '4k3/8/8/8/8/8/8/3BK3',
        '4k3/8/8/8/8/8/8/3NK3',
        '3bk3/8/8/8/8/8/8/4K3',
        '3nk3/8/8/8/8/8/8/4K3',
      ]) {
        expect(
          _end('$pieces w - - 0 1'),
          ChessEnd.notEnoughPieces,
          reason: pieces,
        );
        expect(
          _end('$pieces b - - 0 1'),
          ChessEnd.notEnoughPieces,
          reason: pieces,
        );
      }
    });

    test('a bishop each, on squares of one colour', () {
      // c1 and f4 are dark, c1 and e4 are dark and light.
      expect(
        _end('4k3/8/8/8/5b2/8/8/2B1K3 w - - 0 1'),
        ChessEnd.notEnoughPieces,
      );
      expect(_end('4k3/8/8/8/4b3/8/8/2B1K3 w - - 0 1'), isNull);
    });

    test('near misses: every other combination can still mate', () {
      for (final pieces in const [
        '4k3/8/8/8/8/8/8/3RK3', // a rook
        '4k3/8/8/8/8/8/8/3QK3', // a queen
        '4k3/8/8/8/8/8/P7/4K3', // a pawn
        '4k3/p7/8/8/8/8/8/3BK3', // a pawn on the other side
        '4k3/8/8/8/8/8/8/2NNK3', // two knights
        '4k3/8/8/8/8/8/8/2BBK3', // two bishops
        '3nk3/8/8/8/8/8/8/3NK3', // a knight each
        '3bk3/8/8/8/8/8/8/3NK3', // a bishop against a knight
        '4k3/8/8/8/4b3/8/8/2B1K3', // bishops on different colours
      ]) {
        expect(_end('$pieces w - - 0 1'), isNull, reason: pieces);
      }
    });
  });

  group('when several ends meet (§6)', () {
    test('mate comes before fifty moves', () {
      expect(
        _end('rnb1kbnr/pppp1ppp/8/4p3/6Pq/5P2/PPPPP2P/RNBQKBNR w KQkq - 100 3'),
        ChessEnd.checkmate,
      );
    });

    test('stalemate comes before fifty moves and before not enough pieces', () {
      expect(_end('7k/5Q2/6K1/8/8/8/8/8 b - - 100 90'), ChessEnd.stalemate);
      expect(_end('7k/8/4B1K1/8/8/8/8/8 b - - 0 1'), ChessEnd.stalemate);
    });

    test('not enough pieces comes before fifty moves', () {
      expect(
        _end('4k3/8/8/8/8/8/8/3BK3 w - - 100 90'),
        ChessEnd.notEnoughPieces,
      );
    });

    test('the third repetition comes before fifty moves', () {
      const cycle = 'e1d1 e8d8 d1e1 d8e8';
      final s = playAll(
        fromFen('4k3/8/8/8/8/8/8/R3K3 w - - 92 80'),
        '$cycle $cycle',
      );
      expect((s.quiet, s.history.repetitions), (100, 2));
      expect(rules.ending(s), ChessEnd.repetition);
    });
  });
}
