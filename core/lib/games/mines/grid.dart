/// The board's byte layout and cell geometry (docs/games/mines.md §3). Saves hash these bytes
/// and the solver reads them, so the layout is stable forever.
library;

/// Bits 0–3: how many neighbours hold a mine (0–8).
const countMask = 0x0F;

/// Bit 4: the cell holds a mine.
const mineBit = 0x10;

/// Bit 5: the cell is open.
const openBit = 0x20;

/// Bit 6: the cell carries a flag. Bit 7 is always 0.
const flagBit = 0x40;

/// The largest board: 40 × 40 cells, so a cell index is always below this.
const maxCells = 1600;

/// The index of the cell at column [x], row [y]: cells are numbered row by row.
int cellIndex(int x, int y, int width) => y * width + x;

/// The (dx, dy) steps to a cell's neighbours, in the sheet's fixed order: the row above left to
/// right, then left and right, then the row below. That is also increasing index order.
const _steps = [
  (-1, -1),
  (0, -1),
  (1, -1),
  (-1, 0),
  (1, 0),
  (-1, 1),
  (0, 1),
  (1, 1),
];

/// The neighbours of [cell] on a [width] × [height] board, in the order of sheet §3, without
/// those off the board (no wrap-around).
List<int> neighbours(int cell, int width, int height) {
  final x = cell % width;
  final y = cell ~/ width;
  return [
    for (final (dx, dy) in _steps)
      if (x + dx >= 0 && x + dx < width && y + dy >= 0 && y + dy < height)
        cellIndex(x + dx, y + dy, width),
  ];
}
