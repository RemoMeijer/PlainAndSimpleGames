import 'options.dart';

/// Pile numbers (docs/games/klondike.md §3). Moves and saves refer to piles by these numbers,
/// so they are stable forever; a mirrored layout changes screen positions only.
const stockPile = 0;
const wastePile = 1;

/// The foundation of suit `s` is pile `firstFoundationPile + s` (C8: fixed by suit).
const firstFoundationPile = 2;

/// Column `c` (0–6, left to right) is pile `firstColumnPile + c`.
const firstColumnPile = 6;

const pileCount = 13;
const columnCount = 7;

/// Whether [pile] is one of the four foundations, piles 2–5.
bool isFoundation(int pile) =>
    pile >= firstFoundationPile && pile < firstColumnPile;

/// Whether [pile] is one of the seven columns, piles 6–12.
bool isColumn(int pile) => pile >= firstColumnPile && pile < pileCount;

/// A Klondike position (docs/games/klondike.md §3). Immutable.
///
/// The constructor copies the outer pile list and [down] into unmodifiable lists, but keeps
/// each pile as given, so that `apply` can pass on the piles a move didn't touch instead of
/// copying them. Every pile handed in must therefore already be unmodifiable. A state with the
/// wrong number of piles or `down` counts fails an assert at once, not later in a move.
final class KlondikeState {
  KlondikeState({
    required List<List<int>> piles,
    required List<int> down,
    required this.draw,
    required this.recycles,
    required this.fan,
    required this.moves,
  }) : assert(piles.length == pileCount && down.length == columnCount),
       piles = List.unmodifiable(piles),
       down = List.unmodifiable(down);

  /// The 13 piles by pile number ([stockPile], [wastePile], foundations, columns), each
  /// bottom → top. The stock's last card is the next one drawn.
  final List<List<int>> piles;

  /// Face-down cards at the bottom of each column: `down[c]` belongs to pile
  /// `firstColumnPile + c`. Only columns have face-down cards (besides the stock), so a count
  /// per column replaces a flag per card.
  final List<int> down;

  /// Cards per draw, copied from the options so a move never depends on settings.
  final DrawCount draw;

  /// How often the waste was turned back into the stock. Counted although passes are unlimited
  /// in v1, ready for a pass limit (C3).
  final int recycles;

  /// How many cards of the last draw are still on the waste, 0–3. Display only (C10).
  final int fan;

  /// Every move played, including the cards auto-complete sends up (C11). In the state so Undo
  /// and Restart roll it back (C13).
  final int moves;
}
