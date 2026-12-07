import 'dart:typed_data';

/// A Minesweeper position (docs/games/mines.md §3). Immutable: [cells] is an unmodifiable view,
/// and `apply` builds a new state around a fresh copy.
final class MinesState {
  MinesState({
    required this.width,
    required this.height,
    required this.mines,
    required this.dealt,
    required this.opened,
    required this.flags,
    required this.exploded,
    required Uint8List cells,
  }) : assert(cells.length == width * height),
       cells = cells.asUnmodifiableView();

  final int width;
  final int height;

  /// The options' mine count, also before the deal placed them.
  final int mines;

  /// Whether the deal has its mines (§4.1). Every move is illegal until it does.
  final bool dealt;

  /// How many cells are open, a mine that exploded included.
  final int opened;

  /// How many cells carry a flag.
  final int flags;

  /// The mine whose opening lost the game, or −1.
  final int exploded;

  /// One byte per cell, index `y × width + x`, laid out as `grid.dart` says.
  final Uint8List cells;
}
