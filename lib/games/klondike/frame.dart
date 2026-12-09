import 'package:flutter/widgets.dart';

import '../../l10n/app_localizations.dart';
import '../../session/game_frame.dart';
import 'layout.dart';

/// The Solitaire screen's frame (docs/look.md §8.1): the shared blueprint, with Undo and Deal
/// again as the game's chips and the board placed by [layout], which lies sideways when that
/// gives the bigger cards, with the stock and waste at the bottom of the deck's rail.
GameFrame klondikeFrame(BuildContext context, {required DeckSide deck}) {
  final l10n = AppLocalizations.of(context);
  return GameFrame.of(
    context,
    chipLabels: [l10n.klondikeUndo, l10n.klondikeDealAgain],
    place: (room) => sidewaysRails(
      room.area,
      deck: deck,
      top: room.top,
      bottom: room.bottom,
      rail: room.rail,
    ),
  );
}
