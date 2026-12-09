import '../../engine/rules.dart';
import 'move.dart';
import 'rules.dart';
import 'state.dart';

const _rules = SudokuRules();

/// What an event says happened (docs/games/sudoku.md §6). The app maps each kind to a sound.
enum SudokuEventKind {
  /// [SudokuEvent.number] went into [SudokuEvent.cell]: plays `place`.
  placed,

  /// [SudokuEvent.cell] was emptied: plays `flip`.
  erased,

  /// Pencil mark [SudokuEvent.number] went on or off ([SudokuEvent.on]) in [SudokuEvent.cell]:
  /// plays `flip`.
  noted,

  /// The move filled the board without a clash: plays `win`.
  won,
}

/// One thing a move did. Fields a kind doesn't use are 0 or false.
final class SudokuEvent {
  const SudokuEvent._(
    this.kind, {
    this.cell = 0,
    this.number = 0,
    this.on = false,
  });

  const SudokuEvent.placed(int cell, int number)
    : this._(SudokuEventKind.placed, cell: cell, number: number);
  const SudokuEvent.erased(int cell)
    : this._(SudokuEventKind.erased, cell: cell);
  const SudokuEvent.noted(int cell, int number, {required bool on})
    : this._(SudokuEventKind.noted, cell: cell, number: number, on: on);
  const SudokuEvent.won() : this._(SudokuEventKind.won);

  final SudokuEventKind kind;
  final int cell;
  final int number;
  final bool on;

  @override
  bool operator ==(Object other) =>
      other is SudokuEvent &&
      other.kind == kind &&
      other.cell == cell &&
      other.number == number &&
      other.on == on;

  @override
  int get hashCode => Object.hash(kind, cell, number, on);

  @override
  String toString() => 'SudokuEvent.${kind.name}($cell, $number, $on)';
}

/// The events of [move], played on [before] and giving [after] (docs/ARCHITECTURE.md §8): what
/// the move did, then the win. Notes that a `put` tidied away make no event of their own.
List<SudokuEvent> events(
  SudokuState before,
  SudokuMove move,
  SudokuState after,
) => [
  switch (move.kind) {
    SudokuMoveKind.put => SudokuEvent.placed(move.cell, move.number),
    SudokuMoveKind.erase => SudokuEvent.erased(move.cell),
    SudokuMoveKind.noteOn => SudokuEvent.noted(
      move.cell,
      move.number,
      on: true,
    ),
    SudokuMoveKind.noteOff => SudokuEvent.noted(
      move.cell,
      move.number,
      on: false,
    ),
  },
  if (_rules.outcome(before) != Outcome.won &&
      _rules.outcome(after) == Outcome.won)
    const SudokuEvent.won(),
];
