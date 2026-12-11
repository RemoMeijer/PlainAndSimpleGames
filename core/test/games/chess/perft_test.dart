import 'dart:typed_data';

import 'package:plainsimplegames_core/games/chess/board.dart';
import 'package:plainsimplegames_core/games/chess/fen.dart';
import 'package:plainsimplegames_core/games/chess/zobrist.dart';
import 'package:test/test.dart';

import 'fixtures.dart';

/// Perft, the move generator's main proof (docs/games/chess.md §13): the number of move paths
/// from six well-known positions must match the published counts exactly. Together they cover
/// castling, en passant, promotion, pins and checks. The sheet planned the deepest counts
/// (start to depth 5, the others to 4) as a slow run by hand; they take well under a second, so
/// every run checks them.
void main() {
  for (final p in perftPositions) {
    test('perft ${p.name} to depth ${p.counts.length}', () {
      for (var depth = 1; depth <= p.counts.length; depth++) {
        expect(
          perft(boardFromFen(p.fen), depth),
          p.counts[depth - 1],
          reason: 'depth $depth',
        );
      }
    });
  }

  // Perft counts moves; it can't see a wrong key or a board that unmake left different. This
  // walks the same trees and checks both after every move: the kept key against one computed
  // from scratch, and after unmake the key, the from-scratch key and the clock as before.
  for (final p in perftPositions) {
    test('make keeps the key and unmake restores everything: ${p.name}', () {
      final board = boardFromFen(p.fen);
      final buffers = [for (var i = 0; i <= 3; i++) Int32List(maxMoves)];
      var checked = 0;
      final problems = <String>[];
      void walk(int depth) {
        final moves = buffers[depth];
        final n = board.generate(moves, 0);
        final before = _snapshot(board);
        for (var i = 0; i < n; i++) {
          board.make(moves[i]);
          checked++;
          if (board.key != _freshKey(board)) {
            problems.add('key after ${moves[i]} in ${fenOf(board)}');
          }
          if (depth > 1) walk(depth - 1);
          board.unmake();
          if (_snapshot(board) != before) {
            problems.add('unmake of ${moves[i]} in ${fenOf(board)}');
          }
        }
      }

      walk(3);
      expect(problems.take(5), isEmpty);
      expect(checked, greaterThan(p.counts[2]));
    });
  }

  test('withFlags gives back the flags generate set', () {
    for (final p in perftPositions) {
      final board = boardFromFen(p.fen);
      final moves = Int32List(maxMoves);
      final n = board.generate(moves, 0);
      for (var i = 0; i < n; i++) {
        expect(board.withFlags(moves[i] & moveCodeMask), moves[i]);
      }
    }
  });
}

int _freshKey(Board board) => positionKey(
  board.squares,
  whiteToMove: board.whiteToMove,
  castling: board.castling,
  enPassant: board.enPassant,
);

/// What a board holds, comparable with `==`: the from-scratch key stands for the squares,
/// the side, castling and en passant.
(int, int, int, int) _snapshot(Board board) =>
    (board.key, _freshKey(board), board.quiet, board.ply);
