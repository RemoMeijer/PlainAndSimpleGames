import 'dart:math' as math;

import 'package:flutter/widgets.dart';

/// Where the board and its cells lie on screen (docs/games/mines.md §10, look.md §13.2). The
/// board is shown as it is or transposed, whichever gives the bigger cells; that is only this
/// mapping, `core` doesn't change. Positions are in the board's own coordinates: (0, 0) is the
/// frame's top left.
@immutable
class MinesLayout {
  const MinesLayout._({
    required this.width,
    required this.height,
    required this.transposed,
    required this.cell,
  });

  /// The layout of a [width] × [height] board (core's columns and rows) fitted into [available].
  factory MinesLayout.fit(int width, int height, Size available) {
    double fit(int columns, int rows) => math.min(
      available.width / (columns + 2 * _framePerCell),
      available.height / (rows + 2 * _framePerCell),
    );
    final asIs = fit(width, height);
    final turned = fit(height, width);
    return MinesLayout._(
      width: width,
      height: height,
      // Ties stay as they are.
      transposed: turned > asIs,
      cell: math.max(0, math.max(asIs, turned)),
    );
  }

  /// The frame is 3 pt at 36 pt cells (look.md §13.2).
  static const _framePerCell = 3 / 36;

  /// Zoom goes in until a cell is about this big (docs/games/mines.md §10).
  static const zoomedCell = 44.0;

  /// Core's columns and rows.
  final int width;
  final int height;

  /// Whether core's rows are shown as columns: core's (x, y) is shown at column y, row x.
  final bool transposed;

  /// A cell's side, fitted.
  final double cell;

  /// The columns and rows shown.
  int get columns => transposed ? height : width;
  int get rows => transposed ? width : height;

  /// The frame around the grid, never under 1 pt.
  double get frame => math.max(1, cell * _framePerCell);

  /// The bevel of a closed tile, about 8 % of the cell, never under 1 pt.
  double get bevel => math.max(1, cell * 0.08);

  /// The outer corners: 9 pt at 36 pt cells, scaled with the frame.
  double get radius => frame * 3;

  /// The whole board, frame included.
  Size get size => Size(columns * cell + 2 * frame, rows * cell + 2 * frame);

  /// The grid inside the frame.
  Rect get grid => Rect.fromLTWH(frame, frame, columns * cell, rows * cell);

  /// The largest zoom: a cell then is [zoomedCell] (never below 1, so fitted is the smallest).
  double get maxScale => cell <= 0 ? 1 : math.max(1, zoomedCell / cell);

  /// The column and row (from 0, top left) at which core's [index] is shown.
  (int, int) shownAt(int index) {
    final x = index % width;
    final y = index ~/ width;
    return transposed ? (y, x) : (x, y);
  }

  /// Where core's [index] is shown.
  Rect cellRect(int index) {
    final (column, row) = shownAt(index);
    return Rect.fromLTWH(frame + column * cell, frame + row * cell, cell, cell);
  }

  /// The core index of the cell shown at column [column], row [row].
  int indexAt(int column, int row) =>
      transposed ? column * width + row : row * width + column;

  /// The core index of the cell under [position], or null on the frame or outside the board.
  int? cellAt(Offset position) {
    if (cell <= 0) return null;
    final dx = position.dx - frame;
    final dy = position.dy - frame;
    if (dx < 0 || dy < 0) return null;
    final column = dx ~/ cell;
    final row = dy ~/ cell;
    if (column >= columns || row >= rows) return null;
    return indexAt(column, row);
  }

  @override
  bool operator ==(Object other) =>
      other is MinesLayout &&
      other.width == width &&
      other.height == height &&
      other.transposed == transposed &&
      other.cell == cell;

  @override
  int get hashCode => Object.hash(width, height, transposed, cell);
}
