import 'dart:typed_data';

import 'candidate_grid.dart';
import 'colouring.dart' as colouring;
import 'fish.dart' as fish;
import 'intersections.dart' as intersections;
import 'singles.dart' as singles;
import 'subsets.dart' as subsets;
import 'wings.dart' as wings;

/// The technique tiers of docs/games/sudoku.md §4.1, each adding techniques to the one below.
/// A puzzle's level is the lowest tier that solves it (an Easy puzzle also needs 36 givens,
/// which is the bank's rule, not the grader's).
enum Tier { easy, medium, hard }

/// The techniques the grader knows, easiest first: the order it tries them in, fixed so that a
/// grade never changes. The order follows the sheet's table, tier by tier.
enum Technique {
  fullHouse(Tier.easy, singles.fullHouse),
  nakedSingle(Tier.easy, singles.nakedSingle),
  hiddenSingle(Tier.easy, singles.hiddenSingle),
  pointing(Tier.medium, intersections.pointing),
  claiming(Tier.medium, intersections.claiming),
  nakedPair(Tier.medium, subsets.nakedPair),
  nakedTriple(Tier.medium, subsets.nakedTriple),
  hiddenPair(Tier.medium, subsets.hiddenPair),
  hiddenTriple(Tier.medium, subsets.hiddenTriple),
  nakedQuad(Tier.hard, subsets.nakedQuad),
  hiddenQuad(Tier.hard, subsets.hiddenQuad),
  xWing(Tier.hard, fish.xWing),
  swordfish(Tier.hard, fish.swordfish),
  yWing(Tier.hard, wings.yWing),
  xyzWing(Tier.hard, wings.xyzWing),
  wWing(Tier.hard, wings.wWing),
  simpleColouring(Tier.hard, colouring.simpleColouring);

  const Technique(this.tier, this._step);

  final Tier tier;
  final bool Function(CandidateGrid) _step;

  /// Applies the first instance of this technique that changes [grid], in the technique's fixed
  /// scan order; whether there was one.
  bool apply(CandidateGrid grid) => _step(grid);
}

/// What [grade] found.
final class Grade {
  const Grade._(this.tier, this.grid, this.uses, this.mistake);

  /// The highest tier the solve needed; null when the puzzle is rejected: the allowed
  /// techniques got stuck, its givens clash, or the watch caught a wrong step.
  final Tier? tier;

  /// The grid where the grader stopped (0 = still empty): the solution when [tier] is set.
  final Uint8List grid;

  /// How many steps each technique made, for the techniques that made any.
  final Map<Technique, int> uses;

  /// The step that removed the watched solution's number from a cell, if one did.
  final ({Technique technique, int cell, int number})? mistake;
}

/// Grades [puzzle] (81 numbers, 0 = empty) the way a player solves it (docs/games/sudoku.md
/// §4.1): from the givens it keeps candidates and, step after step, applies the easiest
/// technique that changes something, then starts again from the easiest. It never guesses and
/// never looks at a solution.
///
/// [limit] keeps it to the techniques up to that tier. The sheet defines the levels by such
/// limited runs; one unlimited run gives the same answer, because a limited run makes the same
/// steps until the first one beyond its limit, where it gets stuck.
///
/// [watch], when given, is the known solution: the first step that removes a cell's number in
/// it stops the grade and is reported as [Grade.mistake], so tests can check every step. A
/// watch that disagrees with the givens is an [ArgumentError].
Grade grade(List<int> puzzle, {Tier limit = Tier.hard, List<int>? watch}) {
  final grid = CandidateGrid.fromPuzzle(puzzle, watch: watch);
  if (grid == null) {
    return Grade._(null, Uint8List.fromList(puzzle), const {}, null);
  }
  if (grid.mistake != null) {
    throw ArgumentError.value(watch, 'watch', 'disagrees with the givens');
  }
  final counts = List.filled(Technique.values.length, 0);
  var hardest = Tier.easy;
  ({Technique technique, int cell, int number})? mistake;
  while (!grid.solved && mistake == null) {
    Technique? step;
    for (final technique in Technique.values) {
      if (technique.tier.index > limit.index) break;
      if (technique.apply(grid)) {
        step = technique;
        break;
      }
    }
    if (step == null) break;
    counts[step.index]++;
    if (step.tier.index > hardest.index) hardest = step.tier;
    if (grid.mistake case (:final cell, :final number)) {
      mistake = (technique: step, cell: cell, number: number);
    }
  }
  return Grade._(
    grid.solved && mistake == null ? hardest : null,
    grid.numbers,
    {
      for (final technique in Technique.values)
        if (counts[technique.index] > 0) technique: counts[technique.index],
    },
    mistake,
  );
}
