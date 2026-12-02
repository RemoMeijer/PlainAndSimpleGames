import '../../engine/rules.dart';
import 'cards.dart';
import 'move.dart';
import 'rules.dart';
import 'state.dart';

const _rules = KlondikeRules();

/// Whether the rest of the game plays out by itself (sheet §8): the stock and the waste are
/// empty, every card is face up, and the game isn't won yet. Then every column is a face-up
/// run, so [autoComplete] always plays out to a win.
bool canAutoComplete(KlondikeState s) =>
    s.piles[stockPile].isEmpty &&
    s.piles[wastePile].isEmpty &&
    s.down.every((hidden) => hidden == 0) &&
    _rules.outcome(s) == Outcome.playing;

/// The moves that play out the rest of the game once [canAutoComplete] holds, ending in a win;
/// empty when it doesn't hold. The app appends them to the player's move that made it hold
/// (sheet §8). Each move takes the lowest-ranked column top that fits its foundation, ties by
/// pile order, so the cards go up evenly.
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
