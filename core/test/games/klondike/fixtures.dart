import 'package:plainsimplegames_core/games/klondike/move.dart';
import 'package:plainsimplegames_core/games/klondike/options.dart';
import 'package:plainsimplegames_core/games/klondike/rules.dart';
import 'package:plainsimplegames_core/games/klondike/state.dart';

/// Shared by the Klondike move tests: hand-built states with readable card names.
const rules = KlondikeRules();

/// The card named like `7h` or `Ks`: rank `A23456789TJQK`, then suit `cdhs`. Written out here
/// instead of using `cards.dart`, so the tests pin sheet §3's numbering (`suit * 13 + rank`,
/// suits ♣ ♦ ♥ ♠).
int card(String name) {
  final rank = 'A23456789TJQK'.indexOf(name[0]);
  final suit = 'cdhs'.indexOf(name.substring(1));
  if (name.length != 2 || rank < 0 || suit < 0) {
    throw ArgumentError.value(name, 'name', 'not a card');
  }
  return suit * 13 + rank;
}

/// Cards by name, separated by spaces, bottom → top.
List<int> cards(String names) => [
  for (final name in names.split(' '))
    if (name.isNotEmpty) card(name),
];

/// All 13 cards of [suit] (`c`, `d`, `h` or `s`), ace → king: a full foundation.
String suitRun(String suit) =>
    [for (final rank in 'A23456789TJQK'.split('')) '$rank$suit'].join(' ');

/// A hand-built state. [piles] and [down] are keyed by pile number; missing piles are empty and
/// missing down counts 0. Only what a test looks at needs to be there.
KlondikeState board({
  Map<int, String> piles = const {},
  Map<int, int> down = const {},
  DrawCount draw = DrawCount.one,
  int recycles = 0,
  int fan = 0,
  int moves = 0,
}) => KlondikeState(
  piles: [
    for (var p = 0; p < 13; p++) List.unmodifiable(cards(piles[p] ?? '')),
  ],
  down: [for (var p = 6; p < 13; p++) down[p] ?? 0],
  draw: draw,
  recycles: recycles,
  fan: fan,
  moves: moves,
);

/// `move(from, to, count)` of sheet §5.
KlondikeMove move(int from, int to, [int count = 1]) =>
    KlondikeMove.move(from: from, to: to, count: count);

/// A move value cast from any int, the way a damaged save or a bug could make one.
KlondikeMove cast(int code) => code as KlondikeMove;

/// Every valid move, found by decoding every code below 2^14, in code order.
final List<KlondikeMove> validMoves = [
  for (var code = 0; code < 1 << 14; code++) ?rules.decodeMove(code),
];

/// The moves that are legal in [s], in code order.
List<KlondikeMove> legalMoves(KlondikeState s) => [
  for (final m in validMoves)
    if (rules.isLegal(s, m)) m,
];

/// Every field of [s] as plain, freshly built lists and ints: a deep copy that compares by value.
Map<String, Object> snapshot(KlondikeState s) => {
  'piles': [for (final pile in s.piles) List.of(pile)],
  'down': List.of(s.down),
  'draw': s.draw,
  'recycles': s.recycles,
  'fan': s.fan,
  'moves': s.moves,
};

/// A copy of [s] that differs only in the fields given; the piles are the same lists.
KlondikeState copyWith(
  KlondikeState s, {
  DrawCount? draw,
  int? recycles,
  int? fan,
  int? moves,
}) => KlondikeState(
  piles: s.piles,
  down: s.down,
  draw: draw ?? s.draw,
  recycles: recycles ?? s.recycles,
  fan: fan ?? s.fan,
  moves: moves ?? s.moves,
);

/// What every golden test says when it fails (docs/ARCHITECTURE.md §9, §10).
const frozenSaveFailure =
    'a frozen save no longer loads or no longer matches: the save format, deal or move '
    'encoding changed. Never edit a golden. If the change is intended, bump rulesVersion, '
    'keep this golden and change its test to expect a clean refusal (or a migration), and '
    'add new goldens for the new version (docs/ARCHITECTURE.md §10)';
