import 'dart:typed_data';

import 'package:plainsimplegames_core/games/chess/board.dart';
import 'package:plainsimplegames_core/games/chess/fen.dart';
import 'package:plainsimplegames_core/games/chess/move.dart';
import 'package:plainsimplegames_core/games/chess/options.dart';
import 'package:plainsimplegames_core/games/chess/rules.dart';
import 'package:plainsimplegames_core/games/chess/state.dart';
import 'package:test/test.dart';

const rules = ChessRules();

const twoPlayers = ChessOptions(
  opponent: ChessOpponent.two,
  level: 3,
  side: ChessSidePick.white,
);

/// The state of [fen], a 2-player game unless [human] says otherwise.
ChessState fromFen(String fen, {ChessSide? human}) =>
    ChessState.of(boardFromFen(fen), human: human);

/// The move written as in UCI, such as `e2e4` or `e7e8q`.
ChessMove uci(String text) {
  final from = squareNamed(text.substring(0, 2));
  final to = squareNamed(text.substring(2, 4));
  final promotion = text.length == 5 ? ' nbrq'.indexOf(text[4]) : 0;
  return ChessMove(from, to, promotion: promotion);
}

/// Plays [move] after checking it is legal, and checks that [s] is left exactly as it was.
ChessState play(ChessState s, String move) {
  final m = uci(move);
  expect(rules.isLegal(s, m), isTrue, reason: '$move is legal');
  final board = Uint8List.fromList(s.board);
  final fields = (s.whiteToMove, s.castling, s.enPassant, s.quiet, s.human);
  final history = s.history;
  final after = rules.apply(s, m);
  expect(s.board, board, reason: 'apply left the board unchanged');
  expect((s.whiteToMove, s.castling, s.enPassant, s.quiet, s.human), fields);
  expect(s.history, same(history));
  return after;
}

/// Plays [moves], space-separated UCI moves, in order with [play].
ChessState playAll(ChessState s, String moves) =>
    moves.split(' ').where((m) => m.isNotEmpty).fold(s, play);

/// The number of move paths [depth] plies deep from [board] (perft), counting the last ply's
/// moves without playing them.
int perft(Board board, int depth) {
  final buffers = [for (var i = 0; i <= depth; i++) Int32List(maxMoves)];
  int count(int depth) {
    final moves = buffers[depth];
    final n = board.generate(moves, 0);
    if (depth == 1) return n;
    var nodes = 0;
    for (var i = 0; i < n; i++) {
      board.make(moves[i]);
      nodes += count(depth - 1);
      board.unmake();
    }
    return nodes;
  }

  return depth == 0 ? 1 : count(depth);
}

/// The Chess Programming Wiki's "Perft Results" positions with their node counts by depth
/// (from depth 1).
const perftPositions = [
  (name: 'start', fen: startFen, counts: [20, 400, 8902, 197281, 4865609]),
  (
    name: 'Kiwipete',
    fen: 'r3k2r/p1ppqpb1/bn2pnp1/3PN3/1p2P3/2N2Q1p/PPPBBPPP/R3K2R w KQkq - 0 1',
    counts: [48, 2039, 97862, 4085603],
  ),
  (
    name: 'position 3',
    fen: '8/2p5/3p4/KP5r/1R3p1k/8/4P1P1/8 w - - 0 1',
    counts: [14, 191, 2812, 43238],
  ),
  (
    name: 'position 4',
    fen: 'r3k2r/Pppp1ppp/1b3nbN/nP6/BBP1P3/q4N2/Pp1P2PP/R2Q1RK1 w kq - 0 1',
    counts: [6, 264, 9467, 422333],
  ),
  (
    name: 'position 5',
    fen: 'rnbq1k1r/pp1Pbppp/2p5/8/2B5/8/PPP1NnPP/RNBQK2R w KQ - 1 8',
    counts: [44, 1486, 62379, 2103487],
  ),
  (
    name: 'position 6',
    fen: 'r4rk1/1pp1qppp/p1np1n2/2b1p1B1/2B1P1b1/P1NP1N2/1PP1QPPP/R4RK1 w - - 0 10',
    counts: [46, 2079, 89890, 3894594],
  ),
];
