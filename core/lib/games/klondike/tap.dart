import 'cards.dart';
import 'move.dart';
import 'rules.dart';
import 'state.dart';

const _rules = KlondikeRules();

/// The move a tap on card [index] (0 = bottom) of [pile] means in [state], or null when the tap
/// does nothing (docs/games/klondike.md §7). Never throws, and a non-null result is always legal.
///
/// - Stock (any index): draw, else recycle, else null.
/// - Waste: only the top card responds, so fanned cards under it give null.
/// - Column: only face-up cards, moving the run from [index] up. Its foundation (top card only),
///   then the first non-empty column it fits in pile order 6 → 12, then the leftmost empty
///   column; a king already at the bottom of its column goes to the next empty column to its
///   right, wrapping.
/// - Foundation: only the top card, to a column by the same order (C9).
KlondikeMove? bestTarget(KlondikeState state, int pile, int index) {
  if (pile == stockPile) {
    for (final move in const [KlondikeMove.draw(), KlondikeMove.recycle()]) {
      if (_rules.isLegal(state, move)) return move;
    }
    return null;
  }
  if (pile < 0 || pile >= pileCount) return null;
  final cards = state.piles[pile];
  if (index < 0 || index >= cards.length) return null;
  if (isColumn(pile) && index < state.down[pile - firstColumnPile]) return null;
  // The waste and the foundations only give their top card.
  if (!isColumn(pile) && index != cards.length - 1) return null;

  final count = cards.length - index;
  // The move encoding holds a count of at most 13; a larger one would trip the assert in
  // KlondikeMove.move.
  if (count > 13) return null;
  final targets = <int>[
    if (!isFoundation(pile) && count == 1)
      firstFoundationPile + suitOf(cards[index]),
    for (var to = firstColumnPile; to < pileCount; to++)
      if (to != pile && state.piles[to].isNotEmpty) to,
  ];
  // Every empty column is equally good, so only one is tried: the leftmost. A king already at
  // the bottom of a column gains no move, but players who like a tidy table may still move it:
  // it goes to the next empty column to its right, wrapping, so repeated taps walk it along.
  final columns = pileCount - firstColumnPile;
  final fromBottom = isColumn(pile) && index == 0;
  for (var step = 0; step < columns; step++) {
    final to = fromBottom
        ? firstColumnPile + (pile - firstColumnPile + 1 + step) % columns
        : firstColumnPile + step;
    if (to != pile && state.piles[to].isEmpty) {
      targets.add(to);
      break;
    }
  }
  for (final to in targets) {
    final move = KlondikeMove.move(from: pile, to: to, count: count);
    if (_rules.isLegal(state, move)) return move;
  }
  return null;
}
