import 'dart:typed_data';

import 'board.dart';
import 'move.dart';
import 'pieces.dart';
import 'state.dart';

/// Whether a move in the list gives check, and whether it is mate.
enum MoveMark { none, check, checkmate }

/// A move as chess players write it (docs/games/chess.md §11), in parts: the app puts them
/// together in the player's language ("Nbxd7+", "e8=Q", "O-O").
final class MoveNotation {
  const MoveNotation._({
    required this.piece,
    required this.from,
    required this.to,
    required this.showsFile,
    required this.showsRank,
    required this.takes,
    required this.promotion,
    required this.castling,
    required this.mark,
  });

  /// [move], which must be legal in [before], as it is written there.
  factory MoveNotation.of(ChessState before, ChessMove move) {
    final board = before.toBoard();
    final piece = board.squares[move.from] & 7;
    final flagged = board.withFlags(move.code);
    final takes =
        board.squares[move.to] != empty || flagged & enPassantFlag != 0;

    // Another piece of the same kind that could go there too: name the file if that tells them
    // apart, else the rank, else both. A pawn that takes always names its file.
    var others = 0, onFile = 0, onRank = 0;
    if (piece != pawn && piece != king) {
      final legal = Int32List(maxMoves);
      final count = board.generate(legal, 0);
      for (var i = 0; i < count; i++) {
        final from = legal[i] & 63;
        if ((legal[i] >> 6) & 63 != move.to ||
            from == move.from ||
            board.squares[from] & 7 != piece) {
          continue;
        }
        others++;
        if (fileOf(from) == fileOf(move.from)) onFile++;
        if (rankOf(from) == rankOf(move.from)) onRank++;
      }
    }

    board.make(flagged);
    final check = board.inCheck;
    final mate = check && board.generate(Int32List(maxMoves), 0) == 0;
    return MoveNotation._(
      piece: piece,
      from: move.from,
      to: move.to,
      showsFile: piece == pawn
          ? takes
          : others > 0 && (onFile == 0 || onRank > 0),
      showsRank: onFile > 0,
      takes: takes,
      promotion: move.promotion == 0 ? empty : move.promotion + 1,
      castling: flagged & castlingFlag != 0,
      mark: mate
          ? MoveMark.checkmate
          : check
          ? MoveMark.check
          : MoveMark.none,
    );
  }

  /// The type of the piece that moved (`pieces.dart`): the king when [castling].
  final int piece;

  final int from, to;

  /// Whether [from]'s file and rank are written, to tell the piece from another.
  final bool showsFile, showsRank;

  final bool takes;

  /// The type a pawn became, or [empty].
  final int promotion;

  final bool castling;
  final MoveMark mark;

  /// Whether a [castling] is the long one, on the queen's side.
  bool get long => fileOf(to) < fileOf(from);
}
