/// The board's geometry, computed once: where a knight or king reaches from each square, and
/// the eight rays from each square. The move generator walks
/// these flat tables instead of testing the board's edges on every step.
///
/// Directions are numbered so that `d ^ 1` is the opposite one: 0 north, 1 south, 2 east,
/// 3 west (the rook's), 4 north-east, 5 south-west, 6 north-west, 7 south-east (the bishop's).
library;

import 'dart:typed_data';

const _fileSteps = [0, 0, 1, -1, 1, -1, -1, 1];
const _rankSteps = [1, -1, 0, 0, 1, -1, 1, -1];

/// The first diagonal direction: directions below it are a rook's, from it on a bishop's.
const firstDiagonal = 4;

final _knight = _flatten(
  _jumps(const [
    (1, 2),
    (2, 1),
    (2, -1),
    (1, -2),
    (-1, -2),
    (-2, -1),
    (-2, 1),
    (-1, 2),
  ]),
);
final _king = _flatten(
  _jumps([for (var d = 0; d < 8; d++) (_fileSteps[d], _rankSteps[d])]),
);
final _rays = _flatten([
  for (var s = 0; s < 64; s++)
    for (var d = 0; d < 8; d++) _ray(s, d),
]);

/// Knight targets of square `s`: `knightTargets[knightStart[s] ..< knightStart[s + 1]]`.
final Int16List knightStart = _knight.$1;
final Int8List knightTargets = _knight.$2;

/// King targets of square `s`, the same way.
final Int16List kingStart = _king.$1;
final Int8List kingTargets = _king.$2;

/// The squares of ray `d` from square `s`, nearest first:
/// `raySquares[rayStart[s * 8 + d] ..< rayStart[s * 8 + d + 1]]`.
final Int16List rayStart = _rays.$1;
final Int8List raySquares = _rays.$2;

/// The squares from [square] in direction [d] up to the edge, nearest first.
List<int> _ray(int square, int d) {
  final squares = <int>[];
  var file = (square & 7) + _fileSteps[d];
  var rank = (square >> 3) + _rankSteps[d];
  while (file >= 0 && file < 8 && rank >= 0 && rank < 8) {
    squares.add(rank * 8 + file);
    file += _fileSteps[d];
    rank += _rankSteps[d];
  }
  return squares;
}

/// For each square, the squares one step of [steps] away that are on the board.
List<List<int>> _jumps(List<(int, int)> steps) => [
  for (var s = 0; s < 64; s++)
    [
      for (final (df, dr) in steps)
        if ((s & 7) + df >= 0 &&
            (s & 7) + df < 8 &&
            (s >> 3) + dr >= 0 &&
            (s >> 3) + dr < 8)
          s + dr * 8 + df,
    ],
];

/// [lists] as one flat list of squares and the index where each list starts (one more entry
/// than lists, so list `i` ends where `i + 1` starts).
(Int16List, Int8List) _flatten(List<List<int>> lists) {
  final start = Int16List(lists.length + 1);
  final flat = <int>[];
  for (final (i, list) in lists.indexed) {
    start[i] = flat.length;
    flat.addAll(list);
  }
  start[lists.length] = flat.length;
  return (start, Int8List.fromList(flat));
}
