import 'dart:typed_data';

import '../../engine/rng.dart';

/// A relabelling of the numbers and a re-ordering of the rows and columns that keep every row,
/// column and box a row, column or box (docs/games/sudoku.md §4.3), so a puzzle keeps its one
/// solution and its level.
final class Disguise {
  Disguise._(this._number, this._cell);

  /// Draws a disguise from [rng], in the order the sheet fixes (a saved game's deal does not
  /// depend on it, but the deal vectors do): a shuffle of the numbers 1–9; the order of the
  /// bands; the order of the rows inside each band, band by band as arranged; the order of the
  /// stacks; the order of the columns inside each stack; then `nextInt(2)` = 1 transposes.
  factory Disguise.draw(Rng rng) {
    final relabel = [1, 2, 3, 4, 5, 6, 7, 8, 9];
    rng.shuffle(relabel);
    final rows = _lines(rng);
    final columns = _lines(rng);
    final transpose = rng.nextInt(2) == 1;
    final number = Uint8List(10);
    for (var n = 1; n <= 9; n++) {
      number[n] = relabel[n - 1];
    }
    final cell = Uint8List(81);
    for (var row = 0; row < 9; row++) {
      for (var column = 0; column < 9; column++) {
        final (r, c) = (rows[row], columns[column]);
        cell[r * 9 + c] = transpose ? column * 9 + row : row * 9 + column;
      }
    }
    return Disguise._(number, cell);
  }

  final Uint8List _number;

  /// Where each source cell ends up, as the cell the disguised puzzle shows it at.
  final Uint8List _cell;

  /// The number [n] (0 stays 0) becomes.
  int numberOf(int n) => _number[n];

  /// The cell source cell [cell] moves to.
  int cellOf(int cell) => _cell[cell];

  /// [puzzle] (81 numbers, 0 = empty) disguised.
  Uint8List apply(List<int> puzzle) {
    if (puzzle.length != 81) throw ArgumentError.value(puzzle, 'puzzle');
    final out = Uint8List(81);
    for (var cell = 0; cell < 81; cell++) {
      out[_cell[cell]] = _number[puzzle[cell]];
    }
    return out;
  }
}

/// The old line shown at each new position: for the three bands (or stacks), a shuffled order, then
/// for each place in it a shuffled order of its three lines.
List<int> _lines(Rng rng) {
  final bands = [0, 1, 2];
  rng.shuffle(bands);
  final inside = <List<int>>[];
  for (var i = 0; i < 3; i++) {
    final order = [0, 1, 2];
    rng.shuffle(order);
    inside.add(order);
  }
  return [
    for (var place = 0; place < 3; place++)
      for (var j = 0; j < 3; j++) bands[place] * 3 + inside[place][j],
  ];
}
