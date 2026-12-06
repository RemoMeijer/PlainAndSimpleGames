import 'dart:typed_data';

import 'candidate_grid.dart';
import 'grid.dart';

// Naked and hidden subsets (docs/games/sudoku.md §4.1): pairs and triples are Medium, quads
// Hard. Each function applies the first instance, scanning houses in order and cells or numbers
// lowest first, that removes something, and says whether it found one.

bool nakedPair(CandidateGrid g) => _naked(g, 2);

bool nakedTriple(CandidateGrid g) => _naked(g, 3);

bool nakedQuad(CandidateGrid g) => _naked(g, 4);

bool hiddenPair(CandidateGrid g) => _hidden(g, 2);

bool hiddenTriple(CandidateGrid g) => _hidden(g, 3);

bool hiddenQuad(CandidateGrid g) => _hidden(g, 4);

/// Naked subset: [size] cells of a house whose candidates together are [size] numbers. Those
/// numbers must go in those cells, so the house's other cells lose them.
bool _naked(CandidateGrid g, int size) {
  final masks = Uint16List(9);
  for (final house in houses) {
    for (var i = 0; i < 9; i++) {
      masks[i] = g.candidates[house[i]];
    }
    final found = lockedSet(masks, size, (cells, numbers) {
      var changed = false;
      for (var i = 0; i < 9; i++) {
        if (cells & (1 << i) == 0) changed |= g.remove(house[i], numbers);
      }
      return changed;
    });
    if (found) return true;
  }
  return false;
}

/// Hidden subset: [size] numbers whose places in a house are [size] cells. Those cells must
/// hold those numbers, so they lose every other candidate.
bool _hidden(CandidateGrid g, int size) {
  // places[n - 1]: where in the house number n can go, as a mask of house indexes.
  final places = Uint16List(9);
  for (final house in houses) {
    places.fillRange(0, 9, 0);
    for (var i = 0; i < 9; i++) {
      final mask = g.candidates[house[i]];
      for (var n = 0; n < 9; n++) {
        if (mask & (1 << n) != 0) places[n] |= 1 << i;
      }
    }
    final found = lockedSet(places, size, (numbers, cells) {
      var changed = false;
      for (var i = 0; i < 9; i++) {
        if (cells & (1 << i) != 0) {
          changed |= g.remove(house[i], CandidateGrid.allCandidates & ~numbers);
        }
      }
      return changed;
    });
    if (found) return true;
  }
  return false;
}

/// The search behind subsets and fish: [size] of the nine [masks], each with two to [size]
/// bits, whose bits together are exactly [size]. Calls [apply] with the chosen indexes and the
/// union (both as masks) for each such set, lowest indexes first, until it returns true; then
/// returns true. Masks with fewer than two bits are left out: those are singles, which come
/// first anyway, and leaving them out keeps every set found worthy of its name.
bool lockedSet(
  Uint16List masks,
  int size,
  bool Function(int chosen, int union) apply,
) {
  bool from(int start, int left, int chosen, int union) {
    if (left == 0) return bitCount(union) == size && apply(chosen, union);
    for (var i = start; i <= 9 - left; i++) {
      final count = bitCount(masks[i]);
      if (count < 2 || count > size) continue;
      final grown = union | masks[i];
      if (bitCount(grown) > size) continue;
      if (from(i + 1, left - 1, chosen | 1 << i, grown)) return true;
    }
    return false;
  }

  return from(0, size, 0, 0);
}
