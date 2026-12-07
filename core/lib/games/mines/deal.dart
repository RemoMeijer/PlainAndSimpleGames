import 'grid.dart';

/// A Minesweeper deal: the mine cells (docs/games/mines.md §4.6).
///
/// A class instead of a bare `List<int>`, so every deal is a checked, unmodifiable, strictly
/// increasing list of cells below [maxCells]. Whether it fits the options is `start`'s check.
final class MinesDeal {
  const MinesDeal._(this.mines);

  /// The empty deal (§4.1): no mines yet. Its start state refuses every move.
  static const empty = MinesDeal._([]);

  /// The deal of the generator's [mines], strictly increasing cells below [maxCells].
  factory MinesDeal.placed(List<int> mines) {
    assert(
      [for (var i = 0; i < mines.length; i++) i].every(
        (i) =>
            mines[i] < maxCells &&
            (i == 0 ? mines[i] >= 0 : mines[i] > mines[i - 1]),
      ),
      'strictly increasing cells below $maxCells',
    );
    return MinesDeal._(List.unmodifiable(mines));
  }

  /// Reads a deal from a save: a strictly increasing list of ints in 0–1,599.
  ///
  /// Throws [FormatException] for anything else, and only that, because saves can be damaged
  /// or edited. A JSON number with a fraction (`1.0`) is not an int and is refused.
  factory MinesDeal.decode(Object? json) {
    if (json is! List<Object?>) {
      throw const FormatException('A Minesweeper deal is a list of ints');
    }
    var last = -1;
    for (final cell in json) {
      if (cell is! int || cell <= last || cell >= maxCells) {
        throw const FormatException(
          'A Minesweeper deal is strictly increasing cells 0–1599',
        );
      }
      last = cell;
    }
    return MinesDeal._(List.unmodifiable(json.cast<int>()));
  }

  /// The mine cells in increasing order, unmodifiable. This is also the saved form.
  final List<int> mines;
}
