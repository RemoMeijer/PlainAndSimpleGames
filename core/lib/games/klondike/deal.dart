import '../../engine/rng.dart';

const _deckSize = 52;

/// A Klondike deal: the order of the 52 cards that `start` lays out (docs/games/klondike.md §4).
///
/// A class with only these two constructors, instead of a bare `List<int>`, so every deal is a
/// checked, unmodifiable permutation of 0–51: `start` can lay it out without checking again and
/// never throws, and a caller can't change a deal after it was made.
final class KlondikeDeal {
  KlondikeDeal._(this.cards);

  /// `[0, 1, …, 51]` shuffled by the engine's frozen `Rng(seed).shuffle`, the game's only
  /// random step. The seed is the deal number, so a number always means the same cards.
  factory KlondikeDeal.shuffled(int seed) {
    final cards = List.generate(_deckSize, (i) => i);
    Rng(seed).shuffle(cards);
    return KlondikeDeal._(List.unmodifiable(cards));
  }

  /// Reads a deal from a save: exactly 52 ints that form a permutation of 0–51.
  ///
  /// Throws [FormatException] for anything else, and only that, because saves can be damaged
  /// or edited. A JSON number with a fraction (`1.0`) is not an int and is refused.
  factory KlondikeDeal.decode(Object? json) {
    if (json is! List<Object?> || json.length != _deckSize) {
      throw const FormatException('A Klondike deal is a list of 52 ints');
    }
    final seen = List.filled(_deckSize, false);
    final cards = <int>[];
    for (final card in json) {
      if (card is! int || card < 0 || card >= _deckSize || seen[card]) {
        throw const FormatException(
          'A Klondike deal holds each card 0–51 exactly once',
        );
      }
      seen[card] = true;
      cards.add(card);
    }
    return KlondikeDeal._(List.unmodifiable(cards));
  }

  /// The cards in deal order, unmodifiable. This is also the saved form (sheet §4).
  final List<int> cards;
}
