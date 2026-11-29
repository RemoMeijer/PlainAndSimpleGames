import 'dart:math' as math;

import '../../engine/fnv32.dart';
import '../../engine/rules.dart';
import 'cards.dart';
import 'deal.dart';
import 'move.dart';
import 'options.dart';
import 'state.dart';

/// Columns take the first 1 + 2 + … + 7 cards of a deal; the stock gets the rest.
const _columnCards = columnCount * (columnCount + 1) ~/ 2;

/// A foundation is full, and a suit complete, at 13 cards.
const _suitLength = 13;

const _kingRank = 12;

/// Klondike's rules (docs/games/klondike.md): the engine's `Rules` contract.
final class KlondikeRules
    implements
        Rules<KlondikeOptions, KlondikeDeal, KlondikeState, KlondikeMove> {
  const KlondikeRules();

  /// Stable forever: names the save file and the stats (sheet §1).
  @override
  String get id => 'klondike';

  @override
  int get rulesVersion => 1;

  /// One card per draw (C1).
  @override
  KlondikeOptions get defaultOptions =>
      const KlondikeOptions(draw: DrawCount.one);

  /// Exactly `{"draw": 1}` or `{"draw": 3}` (sheet §2). Settings and saves store this.
  @override
  Object? encodeOptions(KlondikeOptions o) => {'draw': o.draw.cards};

  /// Accepts exactly what [encodeOptions] gives, and throws [FormatException] for anything
  /// else: no other count, no `"1"` or `1.0`, no extra keys (sheet §2).
  @override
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
  @override
  String statsKey(KlondikeOptions o) => switch (o.draw) {
    DrawCount.one => 'draw1',
    DrawCount.three => 'draw3',
  };

  /// The options don't change the deal: a seed gives the same cards for draw 1 and draw 3
  /// (sheet §4).
  @override
  KlondikeDeal deal(KlondikeOptions o, int seed) => KlondikeDeal.shuffled(seed);

  /// The 52 card numbers in deal order (sheet §4): saves store the deal, not the seed.
  @override
  Object? encodeDeal(KlondikeDeal d) => d.cards;

  @override
  KlondikeDeal decodeDeal(Object? json) => KlondikeDeal.decode(json);

  /// Lays out the cards `d` of [deal] exactly as sheet §4 says, which saves depend on: column
  /// `c` gets the slice `d[c(c+1)/2 …]` of `c + 1` cards with only its top card face up, and the
  /// stock gets `d[28..51]` in order, so `d[51]` is drawn first. Plain slices instead of dealing
  /// row by row: just as random with a shuffled deck, and easier to test.
  @override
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

  /// The code is the move itself (sheet §5).
  @override
  int encodeMove(KlondikeMove m) => m.code;

  @override
  KlondikeMove? decodeMove(int code) => KlondikeMove.decode(code);

  /// Sheet §5's legality. Checks the move's structure first: a move value can be cast from any
  /// int, and the kind and fields of an invalid one mean nothing.
  @override
  bool isLegal(KlondikeState s, KlondikeMove m) {
    if (!m.isValid || _isWon(s)) return false;
    final piles = s.piles;
    return switch (m.kind) {
      KlondikeMoveKind.draw => piles[stockPile].isNotEmpty,
      KlondikeMoveKind.recycle =>
        piles[stockPile].isEmpty && piles[wastePile].isNotEmpty,
      KlondikeMoveKind.move => _canMove(s, m.from, m.to, m.count),
    };
  }

  /// Whether the top [count] cards of [from] may go onto [to]. Only the bottom moved card is
  /// compared with the target: a column's face-up cards always form a run, because nothing else
  /// can be put there.
  static bool _canMove(KlondikeState s, int from, int to, int count) {
    final source = s.piles[from];
    // Waste and foundation cards are face up; in a column only those above `down` are.
    final faceUp = isColumn(from)
        ? source.length - s.down[from - firstColumnPile]
        : source.length;
    if (count > faceUp) return false;
    final card = source[source.length - count];
    final target = s.piles[to];
    // C8: every card has one foundation, pile 2 + its suit, filled ace upwards.
    if (isFoundation(to)) {
      return suitOf(card) == to - firstFoundationPile &&
          rankOf(card) == target.length;
    }
    if (target.isEmpty) return rankOf(card) == _kingRank;
    final top = target.last;
    return rankOf(card) == rankOf(top) - 1 && isRed(card) != isRed(top);
  }

  /// Plays a move that [isLegal] allowed. Only the piles the move touches are new lists; the
  /// others are passed on as they are, so a screen can tell by identity what changed.
  @override
  KlondikeState apply(KlondikeState s, KlondikeMove m) => switch (m.kind) {
    KlondikeMoveKind.draw => _draw(s),
    KlondikeMoveKind.recycle => _recycle(s),
    KlondikeMoveKind.move => _move(s, m.from, m.to, m.count),
  };

  /// Cards go one at a time from the stock's top onto the waste, so the last one taken ends on
  /// top, and [KlondikeState.fan] shows how many came (C10).
  static KlondikeState _draw(KlondikeState s) {
    final stock = s.piles[stockPile];
    final drawn = math.min(s.draw.cards, stock.length);
    final kept = stock.length - drawn;
    final piles = List.of(s.piles);
    piles[stockPile] = List.unmodifiable(stock.take(kept));
    piles[wastePile] = List.unmodifiable([
      ...s.piles[wastePile],
      ...stock.sublist(kept).reversed,
    ]);
    return _next(s, piles, fan: drawn);
  }

  /// The waste reversed becomes the stock, so the cards come out in the same order again.
  static KlondikeState _recycle(KlondikeState s) {
    final piles = List.of(s.piles);
    piles[stockPile] = List.unmodifiable(s.piles[wastePile].reversed);
    piles[wastePile] = const [];
    return _next(s, piles, fan: 0, recycles: s.recycles + 1);
  }

  /// Moves the run and, as part of the same move (C4), turns over a column's top card when only
  /// face-down cards are left in it.
  static KlondikeState _move(KlondikeState s, int from, int to, int count) {
    final source = s.piles[from];
    final kept = source.length - count;
    final piles = List.of(s.piles);
    piles[from] = List.unmodifiable(source.take(kept));
    piles[to] = List.unmodifiable([...s.piles[to], ...source.skip(kept)]);
    var down = s.down;
    if (isColumn(from)) {
      final column = from - firstColumnPile;
      final hidden = down[column];
      if (hidden > 0 && kept == hidden) {
        down = List.of(down)..[column] = hidden - 1;
      }
    }
    // Taking the waste's top card leaves one card fewer of the last draw to fan out (C10).
    final fan = from == wastePile ? math.max(0, s.fan - 1) : s.fan;
    return _next(s, piles, down: down, fan: fan);
  }

  /// The state after any move: every kind counts once in `moves` (C11).
  static KlondikeState _next(
    KlondikeState s,
    List<List<int>> piles, {
    List<int>? down,
    required int fan,
    int? recycles,
  }) => KlondikeState(
    piles: piles,
    down: down ?? s.down,
    draw: s.draw,
    recycles: recycles ?? s.recycles,
    fan: fan,
    moves: s.moves + 1,
  );

  /// Won once every foundation is full; never lost in v1 (sheet §9: "no moves left" can't be
  /// told reliably with an endless stock).
  @override
  Outcome outcome(KlondikeState s) => _isWon(s) ? Outcome.won : Outcome.playing;

  static bool _isWon(KlondikeState s) => s.piles
      .getRange(firstFoundationPile, firstColumnPile)
      .every((foundation) => foundation.length == _suitLength);

  /// FNV-1a over the bytes of sheet §3, in exactly that order, because saves store the result:
  /// each pile's length and cards, the down counts, the draw count, then `recycles` as a uint32.
  /// `fan` and `moves` are left out: they never change what is legal. `recycles` doesn't either
  /// yet, but a pass limit (C3) later must not change the hash of existing games.
  @override
  int hash(KlondikeState s) {
    var h = const Fnv32();
    for (final pile in s.piles) {
      h = h.byte(pile.length);
      for (final card in pile) {
        h = h.byte(card);
      }
    }
    for (final hidden in s.down) {
      h = h.byte(hidden);
    }
    return h.byte(s.draw.cards).uint32(s.recycles).value;
  }
}
