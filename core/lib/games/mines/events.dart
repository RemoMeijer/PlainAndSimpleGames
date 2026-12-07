import '../../engine/rules.dart';
import 'grid.dart';
import 'rules.dart';
import 'state.dart';

const _rules = MinesRules();

/// What an event says happened (docs/games/mines.md §6). The app maps each kind to a sound.
enum MinesEventKind {
  /// [MinesEvent.count] cells opened: one plays `flip`, more (an area) play `deal`.
  revealed,

  /// A flag went on or off ([MinesEvent.on]) at [MinesEvent.cell].
  flagged,

  /// The mine at [MinesEvent.cell] went off: the game is lost.
  exploded,

  /// The move opened the last safe cell.
  won,
}

/// One thing a move did. Fields a kind doesn't use are 0 or false.
final class MinesEvent {
  const MinesEvent._(
    this.kind, {
    this.cell = 0,
    this.count = 0,
    this.on = false,
  });

  const MinesEvent.revealed(int count)
    : this._(MinesEventKind.revealed, count: count);
  const MinesEvent.flagged(int cell, {required bool on})
    : this._(MinesEventKind.flagged, cell: cell, on: on);
  const MinesEvent.exploded(int cell)
    : this._(MinesEventKind.exploded, cell: cell);
  const MinesEvent.won() : this._(MinesEventKind.won);

  final MinesEventKind kind;
  final int cell;
  final int count;
  final bool on;

  @override
  bool operator ==(Object other) =>
      other is MinesEvent &&
      other.kind == kind &&
      other.cell == cell &&
      other.count == count &&
      other.on == on;

  @override
  int get hashCode => Object.hash(kind, cell, count, on);

  @override
  String toString() => 'MinesEvent.${kind.name}($cell, $count, $on)';
}

/// The events of the move that turned [before] into [after]: the cells it opened or the flag it
/// changed, then the win; or only the explosion.
List<MinesEvent> events(MinesState before, MinesState after) {
  final changedFlag = after.flags == before.flags
      ? -1
      : Iterable<int>.generate(after.cells.length).firstWhere(
          (c) => (after.cells[c] ^ before.cells[c]) & flagBit != 0,
          orElse: () => -1,
        );
  return [
    // An explosion is the one sound of its move, even when a chord opened cells with it.
    if (after.opened > before.opened && after.exploded < 0)
      MinesEvent.revealed(after.opened - before.opened),
    if (changedFlag >= 0)
      MinesEvent.flagged(
        changedFlag,
        on: after.cells[changedFlag] & flagBit != 0,
      ),
    if (before.exploded < 0 && after.exploded >= 0)
      MinesEvent.exploded(after.exploded),
    if (_rules.outcome(before) != Outcome.won &&
        _rules.outcome(after) == Outcome.won)
      const MinesEvent.won(),
  ];
}
