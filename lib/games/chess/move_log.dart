import 'package:plainsimplegames_core/games/chess/fen.dart';
import 'package:plainsimplegames_core/games/chess/move.dart';
import 'package:plainsimplegames_core/games/chess/notation.dart';
import 'package:plainsimplegames_core/games/chess/rules.dart';
import 'package:plainsimplegames_core/games/chess/state.dart';

const _rules = ChessRules();

/// The moves of the game on the table as they are written, kept up with it one change at a
/// time: a move adds one, an undo drops some, and only another game is worked out anew.
final class ChessMoveLog {
  ChessState _state = _start;
  List<ChessMove> _moves = const [];
  List<MoveNotation> _notes = const [];

  static final _start = ChessState.of(boardFromFen(startFen), human: null);

  /// White's first move first. A new list whenever the moves changed.
  List<MoveNotation> get notes => _notes;

  /// Takes over [state] of a game from the start position.
  void follow(ChessState state) {
    final moves = state.line?.moves ?? const <ChessMove>[];
    var same = 0;
    while (same < moves.length &&
        same < _moves.length &&
        moves[same] == _moves[same]) {
      same++;
    }
    if (same == moves.length && same == _moves.length) return;
    final notes = _notes.sublist(0, same);
    if (same < moves.length) {
      var before = _state;
      if (same < _moves.length) {
        before = _start;
        for (final move in moves.take(same)) {
          before = _rules.apply(before, move);
        }
      }
      for (final move in moves.skip(same)) {
        notes.add(MoveNotation.of(before, move));
        before = _rules.apply(before, move);
      }
    }
    _state = state;
    _moves = moves;
    _notes = List.unmodifiable(notes);
  }
}
