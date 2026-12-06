import 'candidate_grid.dart';
import 'grid.dart';

// The Easy tier (docs/games/sudoku.md §4.1). Each function makes the first placement it finds,
// in a fixed scan order, and says whether it made one.

/// Full house: the last empty cell of a row, column or box.
bool fullHouse(CandidateGrid g) {
  for (final house in houses) {
    var last = -1;
    for (final cell in house) {
      if (g.numbers[cell] != 0) continue;
      if (last >= 0) {
        last = -2;
        break;
      }
      last = cell;
    }
    if (last < 0) continue;
    // In a consistent grid the cell has exactly the missing number left; anything else is a
    // contradiction, which no technique resolves.
    final mask = g.candidates[last];
    if (bitCount(mask) != 1) continue;
    g.place(last, numberOf(mask));
    return true;
  }
  return false;
}

/// Naked single: a cell with one candidate left.
bool nakedSingle(CandidateGrid g) {
  for (var cell = 0; cell < cellCount; cell++) {
    final mask = g.candidates[cell];
    if (mask == 0 || mask & (mask - 1) != 0) continue;
    g.place(cell, numberOf(mask));
    return true;
  }
  return false;
}

/// Hidden single: a number with one place left in a row, column or box.
bool hiddenSingle(CandidateGrid g) {
  for (final house in houses) {
    var once = 0;
    var twice = 0;
    for (final cell in house) {
      final mask = g.candidates[cell];
      twice |= once & mask;
      once |= mask;
    }
    final single = once & ~twice;
    if (single == 0) continue;
    final bit = single & -single;
    for (final cell in house) {
      if (g.candidates[cell] & bit != 0) {
        g.place(cell, numberOf(bit));
        return true;
      }
    }
  }
  return false;
}
