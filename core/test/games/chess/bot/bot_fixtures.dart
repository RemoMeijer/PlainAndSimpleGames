import 'dart:typed_data';

import 'package:plainsimplegames_core/games/chess/board.dart';
import 'package:plainsimplegames_core/games/chess/bot/opening.dart';
import 'package:plainsimplegames_core/games/chess/fen.dart';
import 'package:plainsimplegames_core/games/chess/move.dart';
import 'package:plainsimplegames_core/games/chess/pieces.dart';
import 'package:plainsimplegames_core/games/chess/state.dart';

import '../fixtures.dart';

/// The state of [fen] after [moves] (space-separated UCI moves, each checked legal), so the
/// bot knows the last move.
ChessState after(String fen, [String moves = '']) =>
    playAll(fromFen(fen), moves);

/// A book that knows nothing: for tests of the bot's own thinking at the start position.
final noBook = LineBook(const []);

/// [m] written as in UCI, such as `e2e4`.
String uciOf(ChessMove m) =>
    '${squareName(m.from)}${squareName(m.to)}'
    '${m.promotion == 0 ? '' : ' nbrq'[m.promotion]}';

/// Whether [m] in [s] puts a piece (not a pawn) on a square an enemy pawn attacks while
/// taking less than that piece is worth: a piece given away to a pawn for nothing.
bool givesPieceToPawn(ChessState s, ChessMove m) {
  const values = [0, 100, 320, 330, 500, 900, 0, 0];
  final piece = s.board[m.from];
  final type = piece & 7;
  if (type == pawn || type == king) return false;
  final taken = values[s.board[m.to] & 7];
  if (taken >= values[type]) return false;
  final to = m.to;
  final file = fileOf(to);
  final white = piece < black;
  // An enemy pawn attacks [to] from one rank ahead of it, seen from the mover's side.
  final ahead = white ? to + 8 : to - 8;
  if (ahead < 0 || ahead > 63) return false;
  final enemyPawn = white ? black | pawn : pawn;
  return (file > 0 && s.board[ahead - 1] == enemyPawn) ||
      (file < 7 && s.board[ahead + 1] == enemyPawn);
}

/// Whether the side to move in [b] is mated.
bool isMate(Board b) => b.inCheck && b.generate(Int32List(maxMoves), 0) == 0;

/// Whether [m] in [s] mates at once or forces mate on the next move: every reply leaves a
/// move that mates. Checked by trying everything, independent of the bot.
bool forcesMateInTwo(ChessState s, ChessMove m) {
  final board = s.toBoard();
  board.make(board.withFlags(m.code));
  if (isMate(board)) return true;
  return _matedWithin(board, 1);
}

/// Whether the side to move in [board] forces mate within [moves] of its own moves, by trying
/// everything.
bool matesWithin(Board board, int moves) {
  final mine = Int32List(maxMoves);
  final n = board.generate(mine, 0);
  for (var i = 0; i < n; i++) {
    board.make(mine[i]);
    final forced =
        isMate(board) || (moves > 1 && _matedWithin(board, moves - 1));
    board.unmake();
    if (forced) return true;
  }
  return false;
}

/// Whether every move of the side to move lets the other side mate within [moves].
bool _matedWithin(Board board, int moves) {
  final replies = Int32List(maxMoves);
  final n = board.generate(replies, 0);
  for (var i = 0; i < n; i++) {
    board.make(replies[i]);
    final forced = matesWithin(board, moves);
    board.unmake();
    if (!forced) return false;
  }
  return n > 0;
}
