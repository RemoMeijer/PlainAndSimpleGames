import 'dart:typed_data';

import 'candidate_grid.dart';
import 'subsets.dart';

// Basic fish of the Hard tier (docs/games/sudoku.md §4.1); finned and bigger fish are never
// shipped. Each function applies the first instance, scanning numbers lowest first and rows
// before columns as base lines, that removes something, and says whether it found one.

/// X-Wing: two rows (or columns) where a number has its places in the same two columns (or
/// rows).
bool xWing(CandidateGrid g) => _fish(g, 2);

/// Swordfish: the same with three lines.
bool swordfish(CandidateGrid g) => _fish(g, 3);

/// A fish of [size] lines: [size] base lines whose places for a number lie in [size] cross
/// lines. Each base line holds the number in one of those cross lines, which fills them, so the
/// cross lines lose the number everywhere else.
bool _fish(CandidateGrid g, int size) {
  // places[line]: the cross lines where the number can go in that base line, as a mask.
  final places = Uint16List(9);
  for (var bit = 1; bit <= CandidateGrid.allCandidates; bit <<= 1) {
    for (final rows in const [true, false]) {
      for (var line = 0; line < 9; line++) {
        var mask = 0;
        for (var cross = 0; cross < 9; cross++) {
          if (g.candidates[_cell(rows, line, cross)] & bit != 0) {
            mask |= 1 << cross;
          }
        }
        places[line] = mask;
      }
      final found = lockedSet(places, size, (lines, crosses) {
        var changed = false;
        for (var line = 0; line < 9; line++) {
          if (lines & (1 << line) != 0) continue;
          for (var cross = 0; cross < 9; cross++) {
            if (crosses & (1 << cross) != 0) {
              changed |= g.remove(_cell(rows, line, cross), bit);
            }
          }
        }
        return changed;
      });
      if (found) return true;
    }
  }
  return false;
}

int _cell(bool rows, int line, int cross) =>
    rows ? line * 9 + cross : cross * 9 + line;
