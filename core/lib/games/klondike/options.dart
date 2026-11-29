/// How many cards a draw turns from the stock onto the waste (docs/games/klondike.md §2).
///
/// An enum instead of an int, so options or a state with any other count can't be built.
enum DrawCount {
  one(1),
  three(3);

  const DrawCount(this.cards);

  /// The number of cards, as the options JSON stores it.
  final int cards;
}

/// The options of a Klondike game (docs/games/klondike.md §2). In v1 only the draw count:
/// no scoring (C2), unlimited passes through the stock (C3).
///
/// Options belong to one game: `start` copies them into the state, so a change takes effect
/// from the next game.
///
/// No field has a default here: the C1 default lives only in `KlondikeRules.defaultOptions`, so
/// a change of default can never change what saved options mean.
final class KlondikeOptions {
  const KlondikeOptions({required this.draw});

  final DrawCount draw;
}
