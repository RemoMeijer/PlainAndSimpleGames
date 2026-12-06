import 'candidate_grid.dart';
import 'grid.dart';

// Wings of the Hard tier (docs/games/sudoku.md §4.1): short patterns of cells with two or
// three candidates. Each function applies the first instance, scanning cells lowest first,
// that removes something, and says whether it found one.

/// Y-Wing (XY-Wing): a pivot with candidates {x, y} sees a pincer {x, z} and a pincer {y, z}.
/// Whatever the pivot holds, one pincer is z, so a cell that sees both pincers can't be z.
bool yWing(CandidateGrid g) {
  for (var pivot = 0; pivot < cellCount; pivot++) {
    final xy = g.candidates[pivot];
    if (bitCount(xy) != 2) continue;
    final around = peers[pivot];
    for (var i = 0; i < around.length; i++) {
      final a = around[i];
      final xz = g.candidates[a];
      if (bitCount(xz) != 2 || bitCount(xz & xy) != 1) continue;
      final z = xz & ~xy;
      final yz = (xy & ~xz) | z;
      for (var j = i + 1; j < around.length; j++) {
        final b = around[j];
        if (g.candidates[b] != yz) continue;
        if (_removeSeenByAll(g, z, a, b)) return true;
      }
    }
  }
  return false;
}

/// XYZ-Wing: a pivot with candidates {x, y, z} sees a pincer {x, z} and a pincer {y, z}. One
/// of the three is z, so a cell that sees all three can't be z.
bool xyzWing(CandidateGrid g) {
  for (var pivot = 0; pivot < cellCount; pivot++) {
    final xyz = g.candidates[pivot];
    if (bitCount(xyz) != 3) continue;
    final around = peers[pivot];
    for (var i = 0; i < around.length; i++) {
      final a = around[i];
      final xz = g.candidates[a];
      if (bitCount(xz) != 2 || xz & ~xyz != 0) continue;
      for (var j = i + 1; j < around.length; j++) {
        final b = around[j];
        final yz = g.candidates[b];
        if (bitCount(yz) != 2 || yz & ~xyz != 0 || yz == xz) continue;
        if (_removeSeenByAll(g, xz & yz, a, b, pivot)) return true;
      }
    }
  }
  return false;
}

/// W-Wing: two cells with the same two candidates {x, y} that don't see each other, joined by
/// a strong link on x (a house where x has exactly two places, one seeing each cell). One end
/// of the link is x, so one of the two cells isn't x but y: a cell that sees both can't be y.
bool wWing(CandidateGrid g) {
  for (var a = 0; a < cellCount; a++) {
    final pair = g.candidates[a];
    if (bitCount(pair) != 2) continue;
    for (var b = a + 1; b < cellCount; b++) {
      if (g.candidates[b] != pair || sees(a, b)) continue;
      final low = pair & -pair;
      for (final x in [low, pair ^ low]) {
        if (_linked(g, x, a, b) && _removeSeenByAll(g, pair ^ x, a, b)) {
          return true;
        }
      }
    }
  }
  return false;
}

/// Whether a house has exactly two places for the candidate [bit], neither [a] nor [b], one
/// seeing [a] and the other seeing [b].
bool _linked(CandidateGrid g, int bit, int a, int b) {
  for (final house in houses) {
    var first = -1;
    var second = -1;
    var count = 0;
    for (final cell in house) {
      if (g.candidates[cell] & bit == 0) continue;
      if (++count > 2) break;
      if (count == 1) {
        first = cell;
      } else {
        second = cell;
      }
    }
    if (count != 2 || first == a || first == b || second == a || second == b) {
      continue;
    }
    if ((sees(first, a) && sees(second, b)) ||
        (sees(first, b) && sees(second, a))) {
      return true;
    }
  }
  return false;
}

/// Removes the candidate [bit] from every cell that sees [a], [b] and, when given, [c].
bool _removeSeenByAll(CandidateGrid g, int bit, int a, int b, [int c = -1]) {
  var changed = false;
  for (final cell in peers[a]) {
    if (sees(cell, b) && (c < 0 || sees(cell, c))) {
      changed |= g.remove(cell, bit);
    }
  }
  return changed;
}
