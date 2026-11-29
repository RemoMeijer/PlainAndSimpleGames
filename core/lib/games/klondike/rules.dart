import 'deal.dart';
import 'options.dart';
import 'state.dart';

/// Columns take the first 1 + 2 + … + 7 cards of a deal; the stock gets the rest.
const _columnCards = columnCount * (columnCount + 1) ~/ 2;

/// Klondike's rules (docs/games/klondike.md), in the shape of the engine's `Rules` contract.
final class KlondikeRules {
  const KlondikeRules();

  /// Stable forever: names the save file and the stats (sheet §1).
  String get id => 'klondike';

  int get rulesVersion => 1;

  /// One card per draw (C1).
  KlondikeOptions get defaultOptions =>
      const KlondikeOptions(draw: DrawCount.one);

  /// Exactly `{"draw": 1}` or `{"draw": 3}` (sheet §2). Settings and saves store this.
  Object? encodeOptions(KlondikeOptions o) => {'draw': o.draw.cards};

  /// Accepts exactly what [encodeOptions] gives, and throws [FormatException] for anything
  /// else: no other count, no `"1"` or `1.0`, no extra keys (sheet §2).
  KlondikeOptions decodeOptions(Object? json) {
    if (json is Map<Object?, Object?> && json.length == 1) {
      if (json['draw'] case final int draw) {
        if (draw == 1) return const KlondikeOptions(draw: DrawCount.one);
        if (draw == 3) return const KlondikeOptions(draw: DrawCount.three);
      }
    }
    throw const FormatException(
      'Klondike options are {"draw": 1} or {"draw": 3}',
    );
  }

  /// The fixed stats keys (sheet §2), stable forever.
  String statsKey(KlondikeOptions o) => switch (o.draw) {
    DrawCount.one => 'draw1',
    DrawCount.three => 'draw3',
  };

  /// The options don't change the deal: a seed gives the same cards for draw 1 and draw 3
  /// (sheet §4).
  KlondikeDeal deal(KlondikeOptions o, int seed) => KlondikeDeal.shuffled(seed);

  /// The 52 card numbers in deal order (sheet §4): saves store the deal, not the seed.
  Object? encodeDeal(KlondikeDeal d) => d.cards;

  KlondikeDeal decodeDeal(Object? json) => KlondikeDeal.decode(json);

  /// Lays out the cards `d` of [deal] exactly as sheet §4 says, which saves depend on: column
  /// `c` gets the slice `d[c(c+1)/2 …]` of `c + 1` cards with only its top card face up, and the
  /// stock gets `d[28..51]` in order, so `d[51]` is drawn first. Plain slices instead of dealing
  /// row by row: just as random with a shuffled deck, and easier to test.
  KlondikeState start(KlondikeOptions o, KlondikeDeal deal) {
    final cards = deal.cards;
    final piles = List<List<int>>.filled(pileCount, const []);
    for (var c = 0; c < columnCount; c++) {
      final first = c * (c + 1) ~/ 2;
      piles[firstColumnPile + c] = List.unmodifiable(
        cards.getRange(first, first + c + 1),
      );
    }
    piles[stockPile] = List.unmodifiable(
      cards.getRange(_columnCards, cards.length),
    );
    return KlondikeState(
      piles: piles,
      down: [for (var c = 0; c < columnCount; c++) c],
      draw: o.draw,
      recycles: 0,
      fan: 0,
      moves: 0,
    );
  }
}
