import 'package:plainsimplegames_core/engine/rules.dart';
import 'package:plainsimplegames_core/games/klondike/auto.dart';
import 'package:plainsimplegames_core/games/klondike/move.dart';
import 'package:plainsimplegames_core/games/klondike/rules.dart';
import 'package:plainsimplegames_core/games/klondike/state.dart';
import 'package:plainsimplegames_core/games/klondike/tap.dart';

const _rules = KlondikeRules();

/// Where [card] lies in [state]: its pile and its index there (0 = bottom), or null when the
/// state holds no such card.
({int pile, int index})? locate(KlondikeState state, int card) {
  for (var pile = 0; pile < pileCount; pile++) {
    final index = state.piles[pile].indexOf(card);
    if (index >= 0) return (pile: pile, index: index);
  }
  return null;
}

/// Whether card [index] of [pile] gets a tap handler in [state] (docs/games/klondike.md §7):
/// the stock's top card, the top card of the waste and of each foundation, and every face-up
/// card of a column, while the game is being played.
///
/// Face-down cards, the covered cards of the draw-3 waste and everything once the game is over
/// get none. So when `bestTarget` finds no move for a card that has a handler, the move is
/// illegal rather than meaningless, and the card shakes.
bool isTappable(KlondikeState state, int pile, int index) {
  if (_rules.outcome(state) != Outcome.playing) return false;
  final cards = state.piles[pile];
  if (index < 0 || index >= cards.length) return false;
  if (isColumn(pile)) return index >= state.down[pile - firstColumnPile];
  return index == cards.length - 1;
}

/// Whether the empty stock's slot gets a tap handler in [state]: only when tapping it turns the
/// waste back over. With both piles empty it means nothing, like a face-down card.
bool isEmptyStockTappable(KlondikeState state) =>
    _rules.outcome(state) == Outcome.playing &&
    state.piles[stockPile].isEmpty &&
    state.piles[wastePile].isNotEmpty;

/// The group a tap on card [index] of [pile] plays in [state] (a tap on the stock: any index):
/// the move `bestTarget` picks and nothing else, unless it leaves every card face up with the
/// stock and waste empty; then the finish (`autoComplete`) follows in the same group, so one
/// tap ends the game (sheet §8). Null when the tap has no legal move.
///
/// The finish follows only a player's move, never undo, redo, restart or loading a save
/// (ARCHITECTURE.md §6).
List<KlondikeMove>? tapGroup(KlondikeState state, int pile, int index) {
  final move = bestTarget(state, pile, index);
  return move == null ? null : _withFinish(state, move);
}

/// Whether card [index] of [pile] may be picked up in [state] (sheet §7): every card that takes
/// a tap but the stock's, which only draws.
bool isDraggable(KlondikeState state, int pile, int index) =>
    pile != stockPile && isTappable(state, pile, index);

/// The group a drop of card [index] of [pile], with every card on top of it, onto pile [to]
/// plays in [state]: that explicit move, followed by the finish like [tapGroup]'s. Null when the
/// cards may not be picked up, when they were let go over no pile, or when the move is illegal.
List<KlondikeMove>? dragGroup(
  KlondikeState state,
  int pile,
  int index,
  int? to,
) {
  if (to == null || !isDraggable(state, pile, index)) return null;
  final count = state.piles[pile].length - index;
  final move = KlondikeMove.move(from: pile, to: to, count: count);
  return _rules.isLegal(state, move) ? _withFinish(state, move) : null;
}

List<KlondikeMove> _withFinish(KlondikeState state, KlondikeMove move) => [
  move,
  ...autoComplete(_rules.apply(state, move)),
];
