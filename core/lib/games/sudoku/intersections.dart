import 'candidate_grid.dart';
import 'grid.dart';

// Locked candidates, the first techniques of the Medium tier (docs/games/sudoku.md §4.1): where a
// box meets a row or column. Each function applies the first instance, in a fixed scan order,
// that removes something, and says whether it found one.

/// Pointing: a number whose places in a box all lie in one row or column can go nowhere else
/// in that row or column.
bool pointing(CandidateGrid g) {
  for (var box = 18; box < 27; box++) {
    if (_locked(g, box, rowOf) || _locked(g, box, _columnHouse)) return true;
  }
  return false;
}

/// Claiming: a number whose places in a row or column all lie in one box can go nowhere else
/// in that box.
bool claiming(CandidateGrid g) {
  for (var line = 0; line < 18; line++) {
    if (_locked(g, line, _boxHouse)) return true;
  }
  return false;
}

/// For the first number, lowest first, with two or more places in house [base] that all lie in
/// the one house [other] gives for each of them, removes it from the rest of that house.
bool _locked(CandidateGrid g, int base, int Function(int cell) other) {
  for (var bit = 1; bit <= CandidateGrid.allCandidates; bit <<= 1) {
    var count = 0;
    var target = -1;
    for (final cell in houses[base]) {
      if (g.candidates[cell] & bit == 0) continue;
      final house = other(cell);
      if (count++ == 0) {
        target = house;
      } else if (house != target) {
        target = -1;
        break;
      }
    }
    if (count < 2 || target < 0) continue;
    var changed = false;
    for (final cell in houses[target]) {
      if (!inHouse(base, cell)) changed |= g.remove(cell, bit);
    }
    if (changed) return true;
  }
  return false;
}

int _columnHouse(int cell) => 9 + columnOf(cell);

int _boxHouse(int cell) => 18 + boxOf(cell);
