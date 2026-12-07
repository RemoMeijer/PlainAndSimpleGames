import 'dart:typed_data';

import '../../engine/rng.dart';
import 'grid.dart';
import 'options.dart';
import 'solver.dart';

/// Whether [cell] lies in the 3 × 3 block around [first], which never holds a mine (sheet §4.1).
bool _nearFirst(int cell, int first, int width) =>
    (cell % width - first % width).abs() <= 1 &&
    (cell ~/ width - first ~/ width).abs() <= 1;

/// The cells that may hold a mine around [first], in index order (sheet §4.2).
List<int> _candidates(MinesOptions o, int first) => [
  for (var i = 0; i < o.width * o.height; i++)
    if (!_nearFirst(i, first, o.width)) i,
];

/// Sheet §4.2's plain placement, frozen by test vectors: the candidates in index order,
/// shuffled by `Rng(seed)`, and the first `o.mines` of them. Returned in increasing order.
List<int> plainMines(MinesOptions o, int seed, int first) {
  final candidates = _candidates(o, first);
  Rng(seed).shuffle(candidates);
  return candidates.take(o.mines).toList()..sort();
}

/// Sheet §4.3's no-guess placement: a board the solver clears from [first] without a guess.
///
/// Simon Tatham's idea, in our own code: place the mines at random, solve from [first], and
/// while the solver is stuck, empty or fill a small patch of the unsolved border by trading
/// mines with the unsolved cells farther in, keeping a change unless it leaves more cells
/// unsolved. A run that stops improving starts over from a fresh placement. Every random draw
/// comes from one `Rng(seed)`, and there is no attempt limit: the app stops it (§4.4).
List<int> noGuessMines(MinesOptions o, int seed, int first) {
  final rng = Rng(seed);
  final solver = MinesSolver(o.width, o.height, o.mines);
  final candidates = _candidates(o, first);
  final layout = Uint8List(o.width * o.height);
  while (true) {
    layout.fillRange(0, layout.length, 0);
    rng.shuffle(candidates);
    for (final cell in candidates.take(o.mines)) {
      layout[cell] = mineBit;
    }
    var result = solver.clearFrom(layout, first);
    var best = result.unsolved.length;
    for (var stale = 0; stale < _patience; stale++) {
      if (result.cleared) {
        return [
          for (var i = 0; i < layout.length; i++)
            if (layout[i] != 0) i,
        ];
      }
      final swapped = _perturb(o, layout, result, rng);
      if (swapped.isEmpty) break;
      final next = solver.clearFrom(layout, first);
      if (next.unsolved.length > result.unsolved.length) {
        for (final cell in swapped) {
          layout[cell] ^= mineBit;
        }
        continue;
      }
      result = next;
      if (result.unsolved.length < best) {
        best = result.unsolved.length;
        stale = -1;
      }
    }
  }
}

/// How many changes in a row may fail to shrink the unsolved area before a run starts over.
const _patience = 40;

/// Empties or fills the unsolved border cells around one random border cell, trading mines with
/// the unsolved cells off the border (or, when there are too few, anywhere else unsolved).
/// Returns every cell it toggled, empty when no trade fits.
List<int> _perturb(
  MinesOptions o,
  Uint8List layout,
  ({bool cleared, List<int> unsolved, Uint8List board}) result,
  Rng rng,
) {
  final w = o.width, h = o.height, board = result.board;
  bool onBorder(int cell) =>
      neighbours(cell, w, h).any((n) => board[n] & openBit != 0);
  final border = <int>[], inner = <int>[];
  for (final cell in result.unsolved) {
    (onBorder(cell) ? border : inner).add(cell);
  }
  // A stuck board with no border left: only the count can't tell the closed cells apart.
  final pick = border.isEmpty
      ? inner[rng.nextInt(inner.length)]
      : border[rng.nextInt(border.length)];
  final patch = [
    for (final cell in border.isEmpty ? inner : border)
      if (_nearFirst(cell, pick, w)) cell,
  ];
  final mines = patch.where((c) => layout[c] != 0).length;
  // The cheaper of the two, but never the one that changes nothing.
  final clear =
      mines > 0 && (mines * 2 <= patch.length || mines == patch.length);
  // Clearing moves its mines out to safe cells; filling pulls mines in from elsewhere.
  final need = clear ? mines : patch.length - mines;
  final wantMine = clear ? 0 : mineBit;
  List<int> pool(List<int> from) => [
    for (final c in from)
      if (layout[c] == wantMine && !patch.contains(c)) c,
  ];
  var others = pool(inner);
  if (others.length < need) others = pool(result.unsolved);
  if (others.length < need) return const [];
  rng.shuffle(others);
  final swapped = [
    for (final c in patch)
      if ((layout[c] != 0) == clear) c,
    ...others.take(need),
  ];
  for (final cell in swapped) {
    layout[cell] ^= mineBit;
  }
  return swapped;
}
