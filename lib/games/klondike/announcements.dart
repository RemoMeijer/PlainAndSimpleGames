import 'package:plainsimplegames_core/engine/rules.dart';
import 'package:plainsimplegames_core/games/klondike/events.dart';
import 'package:plainsimplegames_core/games/klondike/move.dart';
import 'package:plainsimplegames_core/games/klondike/rules.dart';
import 'package:plainsimplegames_core/games/klondike/state.dart';

import '../../l10n/app_localizations.dart';
import 'card_names.dart';

const _rules = KlondikeRules();

/// What a screen reader says when the player plays [group] from [before] through [steps]
/// (ARCHITECTURE.md §8): the events of the player's own move, joined into one message so that
/// none is dropped from the reader's queue.
///
/// The finish that may follow the move is not read card by card: after the player's move comes
/// only the win.
String announceGroup(
  AppLocalizations l10n,
  KlondikeState before,
  List<KlondikeMove> group,
  List<KlondikeState> steps,
) {
  final names = cardNames(l10n);
  final first = events(before, group.first, steps.first);
  final parts = [
    for (final event in first)
      _describe(l10n, names, before, steps.first, event),
    // A finish that follows the move plays out to the win without being read card by card.
    if (_rules.outcome(steps.last) == Outcome.won &&
        !first.any((e) => e.kind == KlondikeEventKind.won))
      l10n.klondikeAnnounceWon,
  ];
  return parts.reduce((a, b) => l10n.klondikeAnnounceJoin(a, b));
}

String _describe(
  AppLocalizations l10n,
  List<String> names,
  KlondikeState before,
  KlondikeState after,
  KlondikeEvent event,
) => switch (event.kind) {
  KlondikeEventKind.moved => _moved(l10n, names, before, event),
  KlondikeEventKind.toFoundation => l10n.klondikeAnnounceToFoundation(
    names[event.card],
  ),
  KlondikeEventKind.flipped => l10n.klondikeAnnounceFlipped(names[event.card]),
  KlondikeEventKind.drew => l10n.klondikeAnnounceDrew(
    names[after.piles[wastePile].last],
  ),
  KlondikeEventKind.recycled => l10n.klondikeAnnounceRecycled,
  KlondikeEventKind.won => l10n.klondikeAnnounceWon,
};

String _moved(
  AppLocalizations l10n,
  List<String> names,
  KlondikeState before,
  KlondikeEvent event,
) {
  final cards = event.count > 1
      ? l10n.klondikeAnnounceRun(names[event.card], event.count - 1)
      : names[event.card];
  final target = before.piles[event.to];
  return target.isEmpty
      ? l10n.klondikeAnnounceMovedToEmpty(cards)
      : l10n.klondikeAnnounceMovedOnto(cards, names[target.last]);
}
