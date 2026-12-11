import '../../engine/rules.dart';
import 'move.dart';
import 'pieces.dart';
import 'rules.dart';
import 'state.dart';

const _rules = ChessRules();

/// What an event says happened (docs/games/chess.md §7). The app maps each kind to a sound.
enum ChessEventKind {
  /// A piece went from [ChessEvent.from] to [ChessEvent.to]: plays `place`.
  moved,

  /// [ChessEvent.piece] was taken off [ChessEvent.square] (for en passant, not the square the
  /// pawn moved to): plays `place`.
  captured,

  /// The king castled; its rook went from [ChessEvent.from] to [ChessEvent.to]: plays `place`.
  castled,

  /// The pawn on [ChessEvent.square] became [ChessEvent.piece]: plays `flip`.
  promoted,

  /// The side to move is in check: no sound of its own, the king's mark shows it.
  check,

  /// The game ended as [ChessEvent.end], with [ChessEvent.outcome]: plays `win` when that is
  /// [Outcome.won].
  ended,
}

/// One thing a move did. Fields a kind doesn't use are 0 or null.
final class ChessEvent {
  const ChessEvent._(
    this.kind, {
    this.from = 0,
    this.to = 0,
    this.square = 0,
    this.piece = 0,
    this.outcome,
    this.end,
  });

  const ChessEvent.moved(int from, int to)
    : this._(ChessEventKind.moved, from: from, to: to);
  const ChessEvent.captured(int square, int piece)
    : this._(ChessEventKind.captured, square: square, piece: piece);
  const ChessEvent.castled(int rookFrom, int rookTo)
    : this._(ChessEventKind.castled, from: rookFrom, to: rookTo);
  const ChessEvent.promoted(int square, int piece)
    : this._(ChessEventKind.promoted, square: square, piece: piece);
  const ChessEvent.check() : this._(ChessEventKind.check);
  const ChessEvent.ended(Outcome outcome, ChessEnd end)
    : this._(ChessEventKind.ended, outcome: outcome, end: end);

  final ChessEventKind kind;
  final int from;
  final int to;
  final int square;

  /// A piece as `pieces.dart` numbers it, colour included.
  final int piece;

  final Outcome? outcome;
  final ChessEnd? end;

  @override
  bool operator ==(Object other) =>
      other is ChessEvent &&
      other.kind == kind &&
      other.from == from &&
      other.to == to &&
      other.square == square &&
      other.piece == piece &&
      other.outcome == outcome &&
      other.end == end;

  @override
  int get hashCode => Object.hash(kind, from, to, square, piece, outcome, end);

  @override
  String toString() =>
      'ChessEvent.${kind.name}($from, $to, $square, $piece, $outcome, $end)';
}

/// The events of [move], played on [before] and giving [after] (docs/ARCHITECTURE.md §8): the
/// move, what it took, the rook of a castling, the promotion, then check and the end.
List<ChessEvent> events(ChessState before, ChessMove move, ChessState after) {
  final from = move.from;
  final to = move.to;
  final piece = before.board[from];
  final type = piece & 7;
  final enPassant = type == pawn && to == before.enPassant;
  final capturedSquare = enPassant ? to ^ 8 : to;
  final captured = before.board[capturedSquare];
  final castled = type == king && (to - from).abs() == 2;
  final end = _rules.ending(after);
  return [
    ChessEvent.moved(from, to),
    if (captured != empty) ChessEvent.captured(capturedSquare, captured),
    if (castled)
      to > from
          ? ChessEvent.castled(from + 3, from + 1)
          : ChessEvent.castled(from - 4, from - 1),
    if (move.promotion != 0) ChessEvent.promoted(to, after.board[to]),
    if (_rules.inCheck(after)) const ChessEvent.check(),
    if (end != null && _rules.ending(before) == null)
      ChessEvent.ended(_rules.outcome(after), end),
  ];
}
