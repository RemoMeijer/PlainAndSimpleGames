import '../../engine/rules.dart';
import 'move.dart';
import 'rules.dart';
import 'state.dart';

const _rules = KlondikeRules();

/// What an event says happened (docs/games/klondike.md §6). The app maps each kind to a sound
/// and a screen-reader announcement.
enum KlondikeEventKind {
  /// [KlondikeEvent.count] cards, [KlondikeEvent.card] at the bottom, went from pile
  /// [KlondikeEvent.from] to pile [KlondikeEvent.to], which is not a foundation.
  moved,

  /// [KlondikeEvent.card] turned face up.
  flipped,

  /// [KlondikeEvent.count] cards went from the stock to the waste.
  drew,

  /// The waste went back to the stock.
  recycled,

  /// [KlondikeEvent.card] went onto its foundation.
  toFoundation,

  /// The move filled the last foundation.
  won,
}

/// One thing a move did. Fields a kind doesn't use are 0.
final class KlondikeEvent {
  const KlondikeEvent._(
    this.kind, {
    this.card = 0,
    this.from = 0,
    this.to = 0,
    this.count = 0,
  });

  const KlondikeEvent.moved(int card, int from, int to, int count)
    : this._(
        KlondikeEventKind.moved,
        card: card,
        from: from,
        to: to,
        count: count,
      );
  const KlondikeEvent.flipped(int card)
    : this._(KlondikeEventKind.flipped, card: card);
  const KlondikeEvent.drew(int count)
    : this._(KlondikeEventKind.drew, count: count);
  const KlondikeEvent.recycled() : this._(KlondikeEventKind.recycled);
  const KlondikeEvent.toFoundation(int card)
    : this._(KlondikeEventKind.toFoundation, card: card);
  const KlondikeEvent.won() : this._(KlondikeEventKind.won);

  final KlondikeEventKind kind;
  final int card;
  final int from;
  final int to;
  final int count;

  @override
  bool operator ==(Object other) =>
      other is KlondikeEvent &&
      other.kind == kind &&
      other.card == card &&
      other.from == from &&
      other.to == to &&
      other.count == count;

  @override
  int get hashCode => Object.hash(kind, card, from, to, count);

  @override
  String toString() => 'KlondikeEvent.${kind.name}($card, $from, $to, $count)';
}

/// The events of [move], played on [before] and giving [after] (ARCHITECTURE.md §8): first what
/// the move did, then a card it turned over, then the win.
List<KlondikeEvent> events(
  KlondikeState before,
  KlondikeMove move,
  KlondikeState after,
) => [
  switch (move.kind) {
    KlondikeMoveKind.draw => KlondikeEvent.drew(
      before.piles[stockPile].length - after.piles[stockPile].length,
    ),
    KlondikeMoveKind.recycle => const KlondikeEvent.recycled(),
    KlondikeMoveKind.move when isFoundation(move.to) =>
      KlondikeEvent.toFoundation(before.piles[move.from].last),
    KlondikeMoveKind.move => KlondikeEvent.moved(
      before.piles[move.from][before.piles[move.from].length - move.count],
      move.from,
      move.to,
      move.count,
    ),
  },
  if (move.kind == KlondikeMoveKind.move &&
      isColumn(move.from) &&
      after.down[move.from - firstColumnPile] <
          before.down[move.from - firstColumnPile])
    KlondikeEvent.flipped(after.piles[move.from].last),
  if (_rules.outcome(before) != Outcome.won &&
      _rules.outcome(after) == Outcome.won)
    const KlondikeEvent.won(),
];
