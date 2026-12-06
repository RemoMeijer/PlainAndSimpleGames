import 'dart:typed_data';

/// How many solutions a puzzle has, counted up to two.
enum SolutionCount { none, one, several }

/// What [solveExact] found: the count and, when there is exactly one solution, that solution
/// (81 numbers 1–9, row by row).
typedef ExactResult = ({SolutionCount count, Uint8List? solution});

/// Counts the solutions of [puzzle] (81 numbers, 0 = empty) up to two, by backtracking: the
/// uniqueness check of docs/games/sudoku.md §4.2. Givens that clash give
/// [SolutionCount.none].
///
/// The bank tool runs this for every given it tries to remove, so it allocates only a few small
/// buffers per call and nothing while it searches. It deliberately shares no code with the
/// grader, not even the grid tables, so a bug in one shows up as a disagreement with the other.
ExactResult solveExact(List<int> puzzle) {
  if (puzzle.length != 81) {
    throw ArgumentError.value(puzzle.length, 'puzzle.length', 'must be 81');
  }
  // Masks of the numbers used per row, column and box; bit n stands for number n.
  final used = Uint16List(27);
  final grid = Uint8List(81);
  final open = Uint8List(81);
  var openCount = 0;
  for (var cell = 0; cell < 81; cell++) {
    final n = puzzle[cell];
    if (n < 0 || n > 9) {
      throw ArgumentError.value(n, 'puzzle[$cell]', 'must be 0–9');
    }
    if (n == 0) {
      open[openCount++] = cell;
      continue;
    }
    final bit = 1 << n;
    final (r, c, b) = (_row[cell], _column[cell], _box[cell]);
    if ((used[r] | used[c] | used[b]) & bit != 0) {
      return (count: SolutionCount.none, solution: null);
    }
    used[r] |= bit;
    used[c] |= bit;
    used[b] |= bit;
    grid[cell] = n;
  }

  // An explicit stack instead of recursion: at depth d, open[d] is the cell being tried and
  // untried[d] the numbers it may still take.
  final untried = Uint16List(81);
  var found = 0;
  Uint8List? first;
  var depth = 0;
  var forward = true;
  while (true) {
    if (forward) {
      if (depth == openCount) {
        found++;
        if (found == 2) break;
        first = Uint8List.fromList(grid);
        forward = false;
        continue;
      }
      // The open cell with the fewest options next: it cuts the tree most, and a cell with
      // none ends this branch at once.
      var best = depth;
      var bestCount = 10;
      var bestMask = 0;
      for (var i = depth; i < openCount; i++) {
        final cell = open[i];
        final mask =
            ~(used[_row[cell]] | used[_column[cell]] | used[_box[cell]]) &
            0x3FE;
        final count = _bitCount[mask];
        if (count < bestCount) {
          best = i;
          bestCount = count;
          bestMask = mask;
          if (count <= 1) break;
        }
      }
      final cell = open[best];
      open[best] = open[depth];
      open[depth] = cell;
      untried[depth] = bestMask;
    } else {
      if (depth == 0) break;
      depth--;
      final cell = open[depth];
      final bit = 1 << grid[cell];
      used[_row[cell]] ^= bit;
      used[_column[cell]] ^= bit;
      used[_box[cell]] ^= bit;
      grid[cell] = 0;
    }
    final mask = untried[depth];
    if (mask == 0) {
      forward = false;
      continue;
    }
    final bit = mask & -mask;
    untried[depth] = mask ^ bit;
    final cell = open[depth];
    used[_row[cell]] |= bit;
    used[_column[cell]] |= bit;
    used[_box[cell]] |= bit;
    grid[cell] = bit.bitLength - 1;
    depth++;
    forward = true;
  }
  return switch (found) {
    0 => (count: SolutionCount.none, solution: null),
    1 => (count: SolutionCount.one, solution: first),
    _ => (count: SolutionCount.several, solution: null),
  };
}

// Index into `used` of each cell's row (0–8), column (9–17) and box (18–26).
final _row = Uint8List.fromList([for (var c = 0; c < 81; c++) c ~/ 9]);
final _column = Uint8List.fromList([for (var c = 0; c < 81; c++) 9 + c % 9]);
final _box = Uint8List.fromList([
  for (var c = 0; c < 81; c++) 18 + c ~/ 27 * 3 + c % 9 ~/ 3,
]);

final _bitCount = Uint8List.fromList([for (var m = 0; m < 1024; m++) _ones(m)]);

int _ones(int m) => m == 0 ? 0 : (m & 1) + _ones(m >> 1);
