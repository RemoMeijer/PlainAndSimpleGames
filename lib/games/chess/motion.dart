import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:plainsimplegames_core/games/chess/move.dart';
import 'package:plainsimplegames_core/games/chess/pieces.dart';
import 'package:plainsimplegames_core/games/chess/state.dart';

import 'board_painter.dart';
import 'layout.dart';

/// A piece picked up or put down: as quick as a chip's press (look.md §10.6).
const liftDuration = Duration(milliseconds: 90);

/// A moved piece slides into place, and a piece let go slides back (look.md §13.4: about 150 ms).
const slideDuration = Duration(milliseconds: 150);

/// One piece of a move sliding from [from] to [to].
@immutable
final class SlideLeg {
  const SlideLeg(this.piece, this.from, this.to, {this.lift = 0});

  final int piece;
  final int from, to;

  /// How lifted it starts: 1 for a piece the player had picked up. It settles on the way.
  final double lift;

  /// Where it is drawn [t] of the way (0–1) on the board [g].
  FloatingPiece at(ChessBoardGeometry g, double t) => (
    piece: piece,
    rect: Rect.lerp(g.squareRect(from), g.squareRect(to), t)!,
    lift: lift * (1 - t),
  );
}

/// How a move shows when the board's position changes (sheet §11): its piece slides from its
/// square to the target (the rook too, when castling) and a captured piece fades where it
/// stood.
@immutable
final class MoveSlide {
  const MoveSlide._(this.legs, this.captured);

  /// The slide of [move] from [before] to [after], or null when [after] is not [before] with
  /// [move] played: an undo, a new game, or the bot's first move after the last game. Then
  /// the pieces simply stand where they are.
  static MoveSlide? of(ChessState before, ChessState after, ChessMove move) {
    final (from, to) = (move.from, move.to);
    final piece = before.board[from];
    final landed = after.board[to];
    if (piece == empty || after.board[from] != empty || landed == empty) {
      return null;
    }
    final promoted = piece & 7 == pawn && move.promotion != 0;
    if (landed != piece && !(promoted && landed & black == piece & black)) {
      return null;
    }
    // A promoting pawn slides as a pawn and turns into its piece when it lands.
    final legs = [SlideLeg(piece, from, to)];
    if (piece & 7 == king && (fileOf(to) - fileOf(from)).abs() == 2) {
      final row = rankOf(from) * 8;
      final kingSide = fileOf(to) > fileOf(from);
      final rookFrom = row + (kingSide ? 7 : 0);
      final rookTo = row + (kingSide ? 5 : 3);
      final castle = before.board[rookFrom];
      if (castle & 7 == rook && after.board[rookTo] == castle) {
        legs.add(SlideLeg(castle, rookFrom, rookTo));
      }
    }
    var captured = before.board[to] == empty
        ? null
        : (piece: before.board[to], square: to);
    // En passant: a pawn going aside onto an empty square takes the pawn beside it.
    if (captured == null && piece & 7 == pawn && fileOf(from) != fileOf(to)) {
      final beside = rankOf(from) * 8 + fileOf(to);
      if (before.board[beside] != empty && after.board[beside] == empty) {
        captured = (piece: before.board[beside], square: beside);
      }
    }
    return MoveSlide._(legs, captured);
  }

  /// The moving pieces, the one that moved first.
  final List<SlideLeg> legs;

  /// The piece taken and the square it stood on, if any.
  final ({int piece, int square})? captured;

  /// The same slide with its moving piece starting [lift] high.
  MoveSlide liftedFrom(double lift) => MoveSlide._([
    SlideLeg(legs.first.piece, legs.first.from, legs.first.to, lift: lift),
    ...legs.skip(1),
  ], captured);

  /// The target squares, whose pieces the board leaves to the sliding layer.
  Set<int> get hidden => {for (final leg in legs) leg.to};
}
