import 'package:flutter/foundation.dart';
import 'package:plainsimplegames_core/games/chess/move.dart';
import 'package:plainsimplegames_core/games/chess/pieces.dart';
import 'package:plainsimplegames_core/games/chess/rules.dart';
import 'package:plainsimplegames_core/games/chess/state.dart';

const _rules = ChessRules();

/// The legal moves of a position by the square they start from: what the board's dots, rings
/// and input are built on (docs/games/chess.md §9). Worked out once per position.
final class ChessMoves {
  ChessMoves.of(this.state) {
    for (final move in _rules.legalMoves(state)) {
      (_byFrom[move.from] ??= []).add(move);
    }
  }

  final ChessState state;
  final _byFrom = <int, List<ChessMove>>{};

  /// Whether the side to move has a move at all: none once the game is over.
  bool get any => _byFrom.isNotEmpty;

  /// Whether the piece on [from] may move.
  bool canMove(int from) => _byFrom.containsKey(from);

  /// The squares the piece on [from] may go to.
  Set<int> targets(int from) => {
    for (final move in _byFrom[from] ?? const <ChessMove>[]) move.to,
  };

  /// Whether going from [from] to [to] is a promotion, which needs the player's pick.
  bool promotes(int from, int to) =>
      _byFrom[from]?.any((m) => m.to == to && m.promotion != 0) ?? false;

  /// The legal move from [from] to [to] becoming [promotion] (0 for none), or null.
  ChessMove? move(int from, int to, {int promotion = 0}) {
    for (final m in _byFrom[from] ?? const <ChessMove>[]) {
      if (m.to == to && m.promotion == promotion) return m;
    }
    return null;
  }

  /// Whether a piece of the side to move stands on [square].
  bool isOwn(int square) {
    final piece = state.board[square];
    return piece != empty && (piece & black == 0) == state.whiteToMove;
  }
}

/// What a tap, a pick-up or a drop on the board means (sheet §9): the selection after it, and
/// at most one of a [move] to play, a [promotion] to ask the piece for, or a [refused] square
/// (it shakes or slides back, with the "can't" sound, sheet §7).
@immutable
final class ChessTap {
  const ChessTap({this.selected, this.move, this.promotion, this.refused});

  final int? selected;
  final ChessMove? move;
  final ({int from, int to})? promotion;
  final int? refused;

  @override
  bool operator ==(Object other) =>
      other is ChessTap &&
      other.selected == selected &&
      other.move == move &&
      other.promotion == promotion &&
      other.refused == refused;

  @override
  int get hashCode => Object.hash(selected, move, promotion, refused);

  @override
  String toString() =>
      'ChessTap(selected: $selected, move: ${move?.code}, '
      'promotion: $promotion, refused: $refused)';
}

/// A tap on [square] (null: on the margin) while [selected] is selected. Tap a piece of yours
/// to select it, a dot or ring to move there, the piece again or an empty square to drop the
/// selection (sheet §9). A piece that can't move refuses: yours without a legal move (pinned,
/// or not helping a king in check) or the opponent's that is no capture. Once the game is over
/// nothing happens.
ChessTap tapSquare(ChessMoves moves, int? selected, int? square) {
  if (!moves.any) return const ChessTap();
  if (square == null) return const ChessTap();
  if (selected != null && moves.targets(selected).contains(square)) {
    return _goTo(moves, selected, square);
  }
  if (square == selected) return const ChessTap();
  if (moves.canMove(square)) return ChessTap(selected: square);
  if (moves.state.board[square] != empty) return ChessTap(refused: square);
  return const ChessTap();
}

/// A finger starting to drag from [square]: a piece that may move is picked up (and selected);
/// one that can't refuses, as a tap on it does; an empty square does nothing.
ChessTap pickUp(ChessMoves moves, int square) {
  if (!moves.any) return const ChessTap();
  if (moves.canMove(square)) return ChessTap(selected: square);
  if (moves.state.board[square] != empty) return ChessTap(refused: square);
  return const ChessTap();
}

/// The piece picked up on [from] let go over [to] (null: off the squares). On a dot or ring it
/// moves; back on its own square it stays selected, as after a tap; anywhere else it is
/// refused and slides back.
ChessTap dropPiece(ChessMoves moves, int from, int? to) {
  if (to == from) return ChessTap(selected: from);
  if (to != null && moves.targets(from).contains(to)) {
    return _goTo(moves, from, to);
  }
  return ChessTap(refused: from);
}

ChessTap _goTo(ChessMoves moves, int from, int to) => moves.promotes(from, to)
    ? ChessTap(promotion: (from: from, to: to))
    : ChessTap(move: moves.move(from, to));
