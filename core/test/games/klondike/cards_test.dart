import 'package:plainsimplegames_core/games/klondike/cards.dart';
import 'package:test/test.dart';

// Frozen forever: deals and saves store cards as `suit * 13 + rank` with the suits in the
// order clubs, diamonds, hearts, spades (sheet §3).
void main() {
  test('suit and rank of the aces and kings', () {
    const expected = {
      0: (0, 0), // ace of clubs
      12: (0, 12), // king of clubs
      13: (1, 0), // ace of diamonds
      25: (1, 12), // king of diamonds
      26: (2, 0), // ace of hearts
      38: (2, 12), // king of hearts
      39: (3, 0), // ace of spades
      51: (3, 12), // king of spades
    };
    for (final MapEntry(key: card, value: (suit, rank)) in expected.entries) {
      expect((suitOf(card), rankOf(card)), (suit, rank), reason: 'card $card');
    }
  });

  test('every card is suit * 13 + rank, with each pair exactly once', () {
    final pairs = <(int, int)>{};
    for (var card = 0; card < 52; card++) {
      final (suit, rank) = (suitOf(card), rankOf(card));
      expect(suit, inInclusiveRange(0, 3));
      expect(rank, inInclusiveRange(0, 12));
      expect(suit * 13 + rank, card);
      pairs.add((suit, rank));
    }
    expect(pairs, hasLength(52));
  });

  test('diamonds and hearts are red, clubs and spades black', () {
    for (var card = 0; card < 52; card++) {
      expect(isRed(card), card >= 13 && card <= 38, reason: 'card $card');
    }
  });
}
