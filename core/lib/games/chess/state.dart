import 'dart:typed_data';

import 'board.dart';
import 'move.dart';
import 'options.dart';

/// One node of a game's position history (docs/games/chess.md §3): a position key and the
/// node of the position before it. Each new state adds one node and shares the rest with the
/// state before it, so the chain costs one small object per move.
///
/// The chain starts over after a capture, a pawn move or the loss of a castling right: no
/// position before such a move can come again.
final class PositionHistory {
  const PositionHistory(this.key, [this.previous]);

  /// The position key (sheet §3) of this position.
  final int key;

  /// The position before this one, or null where the chain starts.
  final PositionHistory? previous;

  /// How often this position occurred before in the chain: 2 means this is its third time.
  int get repetitions {
    var count = 0;
    for (var node = previous; node != null; node = node.previous) {
      if (node.key == key) count++;
    }
    return count;
  }
}

/// A chess position as the game keeps it (sheet §3). Immutable: [board] is an unmodifiable
/// view, and `apply` builds a new state around a fresh copy.
final class ChessState {
  ChessState({
    required Uint8List board,
    required this.whiteToMove,
    required this.castling,
    required this.enPassant,
    required this.quiet,
    required this.human,
    required this.history,
    this.ply = 0,
    this.lastMove,
  }) : assert(board.length == 64),
       board = board.asUnmodifiableView();

  /// The state of [b] as it stands, with [human] and a history that starts here.
  ChessState.of(Board b, {required this.human, this.ply = 0, this.lastMove})
    : board = Uint8List.fromList(b.squares).asUnmodifiableView(),
      whiteToMove = b.whiteToMove,
      castling = b.castling,
      enPassant = b.enPassant,
      quiet = b.quiet,
      history = PositionHistory(b.key);

  /// The piece on each square, 0–63 (`pieces.dart`).
  final Uint8List board;

  final bool whiteToMove;

  /// The castling rights, bit 0–3 (`pieces.dart`).
  final int castling;

  /// The square a pawn just passed over in a double step, when a pawn of the side to move
  /// stands next to it; otherwise -1.
  final int enPassant;

  /// Plies since the last capture or pawn move (the fifty-move rule).
  final int quiet;

  /// The player's side against the bot, or null in a 2-player game.
  final ChessSide? human;

  /// This position's key and the ones before it that could still repeat.
  final PositionHistory history;

  /// Plies played since the game's start position: the bot's book depth counts them
  /// (sheet §8.6).
  ///
  /// This and [lastMove] are not in the hash or the save: they don't change what is legal,
  /// and a save rebuilds them by replaying its moves.
  final int ply;

  /// The move that led here, or null at the start: the bot sees moves near it more easily and
  /// follows the exchange on its square (sheet §8.2, §8.4).
  final ChessMove? lastMove;

  /// The position key (sheet §3).
  int get key => history.key;

  /// A fresh [Board] of this position, to play or generate on.
  Board toBoard() => Board(
    board,
    whiteToMove: whiteToMove,
    castling: castling,
    enPassant: enPassant,
    quiet: quiet,
  );
}
