/// The suit of [card]: 0 clubs, 1 diamonds, 2 hearts, 3 spades (docs/games/klondike.md §3).
///
/// A card is an int 0–51, `suit * 13 + rank`. Deals and saves store these ints, so the numbering
/// and this suit order are stable forever. A card's foundation is pile 2 + its suit.
int suitOf(int card) => card ~/ 13;

/// The rank of [card]: 0 ace, 1 two, …, 10 jack, 11 queen, 12 king (docs/games/klondike.md §3).
int rankOf(int card) => card % 13;

/// Whether [card] is red (diamonds or hearts); clubs and spades are black. Columns alternate
/// colours, and safe auto-moves look at the other colour's foundations.
bool isRed(int card) {
  final suit = suitOf(card);
  return suit == 1 || suit == 2;
}
