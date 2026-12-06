import 'dart:typed_data';

import 'grid.dart';

/// A grid as a player solving by reasoning sees it: the numbers placed so far and, for each
/// empty cell, the numbers still possible there (its candidates). The grader's techniques read
/// it directly and change it only through [place] and [remove], which keep it consistent and
/// let the watch see every change.
final class CandidateGrid {
  /// Starts a solve: givens are placed and each empty cell's candidates are the numbers none of
  /// its peers hold. Null when two givens clash, since no reasoning starts from that.
  ///
  /// [watch], when given, is a known solution: the first change that removes a cell's number in
  /// it is kept as [mistake]. It is for tests that check every step of the grader.
  static CandidateGrid? fromPuzzle(List<int> puzzle, {List<int>? watch}) {
    _check(puzzle, 'puzzle', lowest: 0);
    final grid = CandidateGrid._(
      Uint8List(cellCount),
      Uint16List(cellCount)..fillRange(0, cellCount, allCandidates),
      _watchOf(watch),
    );
    for (var cell = 0; cell < cellCount; cell++) {
      final n = puzzle[cell];
      if (n == 0) continue;
      if (grid.candidates[cell] & (1 << (n - 1)) == 0) return null;
      grid.place(cell, n);
    }
    return grid;
  }

  /// A position in the middle of a solve, as a guide shows it: [numbers] (0 = empty) and each
  /// cell's [candidates] (bit `n − 1` = number `n`; ignored for filled cells).
  CandidateGrid.position(
    List<int> numbers,
    List<int> candidates, {
    List<int>? watch,
  }) : this._(
         Uint8List.fromList(numbers),
         Uint16List.fromList([
           for (var cell = 0; cell < cellCount; cell++)
             numbers[cell] == 0 ? candidates[cell] & allCandidates : 0,
         ]),
         _watchOf(watch),
       );

  CandidateGrid._(this.numbers, this.candidates, this._watch)
    : _open = numbers.where((n) => n == 0).length;

  /// The mask of all nine candidates.
  static const allCandidates = 0x1FF;

  /// The number in each cell, 0 when empty.
  final Uint8List numbers;

  /// Each cell's candidates, bit `n − 1` for number `n` (as notes in the game state); 0 for a
  /// filled cell.
  final Uint16List candidates;

  final Uint8List? _watch;
  int _open;

  /// The first change that removed the watched solution's number from a cell, or null.
  ({int cell, int number})? mistake;

  bool get solved => _open == 0;

  /// Writes [n] in the empty [cell] and removes it from the candidates of the cell's peers.
  void place(int cell, int n) {
    final watched = _watch?[cell];
    if (watched != null && watched != n) _slip(cell, watched);
    _fill(cell, n);
  }

  /// Removes the candidates in [mask] from [cell]; whether any were there.
  bool remove(int cell, int mask) {
    final removed = candidates[cell] & mask;
    if (removed == 0) return false;
    final watched = _watch?[cell];
    if (watched != null && removed & (1 << (watched - 1)) != 0) {
      _slip(cell, watched);
    }
    candidates[cell] ^= removed;
    return true;
  }

  void _fill(int cell, int n) {
    numbers[cell] = n;
    candidates[cell] = 0;
    _open--;
    final bit = 1 << (n - 1);
    for (final peer in peers[cell]) {
      remove(peer, bit);
    }
  }

  void _slip(int cell, int number) => mistake ??= (cell: cell, number: number);

  static Uint8List? _watchOf(List<int>? watch) {
    if (watch == null) return null;
    _check(watch, 'watch', lowest: 1);
    return Uint8List.fromList(watch);
  }

  static void _check(List<int> cells, String name, {required int lowest}) {
    if (cells.length != cellCount) {
      throw ArgumentError.value(cells.length, '$name.length', 'must be 81');
    }
    for (final n in cells) {
      if (n < lowest || n > 9) {
        throw ArgumentError.value(n, name, 'holds a number outside $lowest–9');
      }
    }
  }
}

/// How many candidates [mask] holds.
int bitCount(int mask) => _bitCount[mask];

/// The lowest number in the candidate [mask] (bit `n − 1` = number `n`).
int numberOf(int mask) => (mask & -mask).bitLength;

final _bitCount = Uint8List.fromList([
  for (var mask = 0; mask <= CandidateGrid.allCandidates; mask++) _ones(mask),
]);

int _ones(int mask) => mask == 0 ? 0 : (mask & 1) + _ones(mask >> 1);
