import '../../engine/rules.dart';
import 'cards.dart';
import 'move.dart';
import 'rules.dart';
import 'state.dart';

const _rules = KlondikeRules();

/// The safe auto-moves to the foundations that follow the player's move [playerMove], computed
/// on the state [after] it (docs/games/klondike.md §8). The app appends them to the player's move
/// and plays the whole group, so each move is legal after the ones before it.
///
/// Each pass checks the waste's top card, then the column tops in pile order 6 → 12, plays the
/// first safe card that can go up, and starts again until none can. Turning over a card happens
/// inside `apply`, so the cascade carries on onto a card the last move uncovered.
///
/// Empty when the player took a card off a foundation, so it doesn't jump straight back. Only
/// the "safe" level exists: the setting for off/always doesn't, so there is no parameter for it.
List<KlondikeMove> autoMoves(KlondikeState after, KlondikeMove playerMove) {
  if (playerMove.isValid &&
      playerMove.kind == KlondikeMoveKind.move &&
      isFoundation(playerMove.from)) {
    return const [];
  }
  final moves = <KlondikeMove>[];
  var state = after;
  while (true) {
    final next = _nextSafeMove(state);
    if (next == null) return moves;
    moves.add(next);
    state = _rules.apply(state, next);
  }
}

/// The first safe, legal move of the waste's top card or a column top to its foundation.
KlondikeMove? _nextSafeMove(KlondikeState s) {
  for (var pile = wastePile; pile < pileCount; pile++) {
    if (pile > wastePile && !isColumn(pile)) continue;
    final source = s.piles[pile];
    if (source.isEmpty) continue;
    final card = source.last;
    if (!_isSafe(s, card)) continue;
    final move = KlondikeMove.move(
      from: pile,
      to: firstFoundationPile + suitOf(card),
      count: 1,
    );
    if (_rules.isLegal(s, move)) return move;
  }
  return null;
}

/// Sheet §8: an ace or a two, or a card whose two possible children (the next lower cards of the
/// other colour) are already on the foundations.
bool _isSafe(KlondikeState s, int card) {
  final rank = rankOf(card);
  if (rank <= 1) return true;
  // Foundations by suit: clubs 2, diamonds 3, hearts 4, spades 5. The other colour of a red
  // card is clubs and spades, of a black card diamonds and hearts.
  final (a, b) = isRed(card) ? (2, 5) : (3, 4);
  return s.piles[a].length >= rank && s.piles[b].length >= rank;
}

/// Whether the Finish button shows (sheet §8): the stock and the waste are empty, every card is
/// face up, and the game isn't won yet. Then every column is a face-up run, so [autoComplete]
/// always plays out to a win.
bool canAutoComplete(KlondikeState s) =>
    s.piles[stockPile].isEmpty &&
    s.piles[wastePile].isEmpty &&
    s.down.every((hidden) => hidden == 0) &&
    _rules.outcome(s) == Outcome.playing;

/// The moves that play out the rest of the game once [canAutoComplete] holds, as one group
/// ending in a win (sheet §8); empty when it doesn't hold. Each move takes the lowest-ranked
/// column top that fits its foundation, ties by pile order, so the cards go up evenly.
List<KlondikeMove> autoComplete(KlondikeState s) {
  if (!canAutoComplete(s)) return const [];
  final moves = <KlondikeMove>[];
  var state = s;
  while (_rules.outcome(state) == Outcome.playing) {
    KlondikeMove? best;
    var bestRank = 13;
    for (var pile = firstColumnPile; pile < pileCount; pile++) {
      final column = state.piles[pile];
      if (column.isEmpty || rankOf(column.last) >= bestRank) continue;
      final move = KlondikeMove.move(
        from: pile,
        to: firstFoundationPile + suitOf(column.last),
        count: 1,
      );
      if (!_rules.isLegal(state, move)) continue;
      best = move;
      bestRank = rankOf(column.last);
    }
    // Only a hand-built board that breaks the rules of play can get stuck here.
    if (best == null) return moves;
    moves.add(best);
    state = _rules.apply(state, best);
  }
  return moves;
}
