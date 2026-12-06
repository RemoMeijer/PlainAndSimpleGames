import 'dart:typed_data';

import 'candidate_grid.dart';
import 'grid.dart';

/// Simple Colouring, the last technique of the Hard tier (docs/games/sudoku.md §4.1), for one
/// number at a time. A house where the number has exactly two places links them: one of the two
/// holds it. A cluster of such links alternates two colours, and one colour holds the number in
/// every one of its cells. Two rules follow:
///
/// - colour wrap: two cells of one colour see each other, so that colour is false and all its
///   cells lose the number;
/// - colour trap: a cell outside the cluster that sees both colours loses the number.
///
/// Applies the first rule that removes something, scanning numbers lowest first and clusters by
/// their lowest cell, wrap before trap, and says whether it found one.
bool simpleColouring(CandidateGrid g) {
  // 1 or 2 once a cell is in a cluster; earlier clusters keep theirs, which only stops their
  // cells from starting a cluster again.
  final colour = Uint8List(cellCount);
  final cluster = Uint8List(cellCount);
  for (var bit = 1; bit <= CandidateGrid.allCandidates; bit <<= 1) {
    colour.fillRange(0, cellCount, 0);
    for (var start = 0; start < cellCount; start++) {
      if (g.candidates[start] & bit == 0 || colour[start] != 0) continue;
      colour[start] = 1;
      cluster[0] = start;
      var size = 1;
      for (var next = 0; next < size; next++) {
        final cell = cluster[next];
        for (final house in _housesOf(cell)) {
          final other = _partner(g, bit, house, cell);
          if (other < 0 || colour[other] != 0) continue;
          colour[other] = colour[cell] ^ 3;
          cluster[size++] = other;
        }
      }
      final cells = Uint8List.sublistView(cluster, 0, size);
      if (size > 1 &&
          (_wrap(g, bit, colour, cells) || _trap(g, bit, colour, cells))) {
        return true;
      }
    }
  }
  return false;
}

bool _wrap(CandidateGrid g, int bit, Uint8List colour, Uint8List cells) {
  for (var i = 0; i < cells.length; i++) {
    for (var j = i + 1; j < cells.length; j++) {
      final a = cells[i];
      final b = cells[j];
      if (colour[a] != colour[b] || !sees(a, b)) continue;
      for (final cell in cells) {
        if (colour[cell] == colour[a]) g.remove(cell, bit);
      }
      return true;
    }
  }
  return false;
}

bool _trap(CandidateGrid g, int bit, Uint8List colour, Uint8List cells) {
  var changed = false;
  for (var cell = 0; cell < cellCount; cell++) {
    if (g.candidates[cell] & bit == 0 || cells.contains(cell)) continue;
    var seen = 0;
    for (final other in cells) {
      if (sees(cell, other)) seen |= colour[other];
    }
    if (seen == 3) changed |= g.remove(cell, bit);
  }
  return changed;
}

/// The other place of the candidate [bit] in [house] when [cell] is one of exactly two, or -1.
int _partner(CandidateGrid g, int bit, int house, int cell) {
  var other = -1;
  for (final c in houses[house]) {
    if (c == cell || g.candidates[c] & bit == 0) continue;
    if (other >= 0) return -1;
    other = c;
  }
  return other;
}

List<int> _housesOf(int cell) => [
  rowOf(cell),
  9 + columnOf(cell),
  18 + boxOf(cell),
];
