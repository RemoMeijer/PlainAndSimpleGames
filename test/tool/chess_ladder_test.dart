import 'package:flutter_test/flutter_test.dart';
import 'package:plainsimplegames_core/games/chess/fen.dart';
import 'package:plainsimplegames_core/games/chess/move.dart';
import 'package:plainsimplegames_core/games/chess/rules.dart';
import 'package:plainsimplegames_core/games/chess/state.dart';

import '../../tool/chess_ladder.dart';
import '../../tool/chess_player.dart';

ChessState _position(String fen) =>
    ChessState.of(boardFromFen(fen), human: null);

ChessMove _move(String uci) =>
    ChessMove(squareNamed(uci.substring(0, 2)), squareNamed(uci.substring(2)));

bool _lost(String fen, String move, String reply) =>
    takenForNothing(_position(fen), _move(move), _move(reply));

void main() {
  group('takenForNothing', () {
    test('a knight moved to where a pawn takes it, undefended', () {
      const fen = '4k3/8/4p3/8/8/2N5/8/4K3 w - - 0 1';
      expect(_lost(fen, 'c3d5', 'e6d5'), isTrue);
    });

    test('not when the reply takes something else or nothing', () {
      const fen = '4k3/8/4p3/8/8/2N5/8/4K3 w - - 0 1';
      expect(_lost(fen, 'c3d5', 'e8d7'), isFalse);
      expect(_lost(fen, 'c3e4', 'e6e5'), isFalse);
    });

    test('not when the recapture wins it back', () {
      // Rook takes the rook on d8 and is taken by the other rook: an even trade.
      const fen = 'r2r2k1/5ppp/8/8/8/8/5PPP/3R2K1 w - - 0 1';
      expect(_lost(fen, 'd1d8', 'a8d8'), isFalse);
    });

    test('a bishop for a knight is a trade', () {
      const fen = '4k3/8/4p3/3n4/8/8/6B1/4K3 w - - 0 1';
      expect(_lost(fen, 'g2d5', 'e6d5'), isFalse);
    });

    test('a queen for a defended pawn is a loss', () {
      const fen = '4k3/8/4p3/3p4/8/8/8/3QK3 w - - 0 1';
      expect(_lost(fen, 'd1d5', 'e6d5'), isTrue);
    });

    test('a pawn taken en passant', () {
      const fen = '4k3/8/8/8/3p4/8/4P3/4K3 w - - 0 1';
      expect(_lost(fen, 'e2e4', 'd4e3'), isTrue);
    });
  });

  test('exchange stops when taking pays no more', () {
    final board = boardFromFen('4k3/8/4p3/3p4/8/8/8/3QK3 w - - 0 1');
    expect(exchange(board, squareNamed('d5')), 0);
  });

  test('score to Elo and its margin', () {
    expect(eloOf(0.5), 0);
    expect(eloOf(0.64), closeTo(100, 0.5));
    expect(eloOf(1), double.infinity);

    final even = rate([for (var i = 0; i < 100; i++) i.isEven ? 1 : 0]);
    expect(even.score, 0.5);
    expect(even.elo, 0);
    // 1.96 · sqrt(0.25 / 99) = 0.0985 either way, about 69 Elo.
    expect(even.margin, closeTo(69, 1));

    expect(rate([1, 1, 1]).margin, double.infinity);
    expect(rate([0.5, 0.5]).margin, 0);
  });

  group('arguments', () {
    test('default: every adjacent pair', () {
      final args = parseArgs([]);
      expect(args.pairs, [for (var l = 1; l < 10; l++) (l, l + 1)]);
      expect((args.games, args.seed, args.jobs), (200, 1, 4));
      expect(args.comparesBuilds, isFalse);
    });

    test('one pair, or two programs at one level', () {
      expect(parseArgs(['--a', '3', '--b', '5']).pairs, [(3, 5)]);
      final builds = parseArgs(['--a-exe', 'x', '--b-exe', 'y']);
      expect(builds.pairs, [(10, 10)]);
      expect(builds.comparesBuilds, isTrue);
    });

    test('what is refused', () {
      for (final line in [
        '--a 3',
        '--a 0 --b 2',
        '--a-exe x',
        '--level 3',
        '--a-exe x --b-exe y --a 1 --b 2',
        '--a-exe x --b-exe y --games 3',
        '--games',
        '--games no',
        '--jobs 0',
        '--fast 1',
        '--seed 1 --seed 2',
      ]) {
        expect(
          () => parseArgs(line.split(' ')),
          throwsFormatException,
          reason: line,
        );
      }
    });
  });

  test('the same arguments give the same games', () {
    final args = parseArgs(['--games', '4', '--seed', '7']);
    expect(tasksFor(args, 1, 2), tasksFor(args, 1, 2));
    expect(tasksFor(args, 1, 2).map((t) => t.aIsWhite), [
      true,
      false,
      true,
      false,
    ]);
  });

  test('the player answers a request with a legal move in UCI', () {
    final reply = answer('1 5 e2e4 e7e5');
    var state = startState();
    for (final uci in ['e2e4', 'e7e5', reply]) {
      state = const ChessRules().apply(state, moveOf(state, uci));
    }
    expect(state.ply, 3);
  });
}
