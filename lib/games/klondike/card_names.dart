import 'package:plainsimplegames_core/games/klondike/cards.dart';

import '../../l10n/app_localizations.dart';

/// The keywords of the ARB select messages for ranks, by rank (0 = ace). They only pick a case;
/// what each language shows for it lives in the ARB files (docs/ARCHITECTURE.md §9).
const _rankKeys = [
  'ace',
  'two',
  'three',
  'four',
  'five',
  'six',
  'seven',
  'eight',
  'nine',
  'ten',
  'jack',
  'queen',
  'king',
];

/// Like [_rankKeys], by suit in the sheet's order ♣ ♦ ♥ ♠.
const _suitKeys = ['clubs', 'diamonds', 'hearts', 'spades'];

/// The rank shown in a card's corner index, by rank (0 = ace): "A", "2", … "K" in English, other
/// letters in other languages.
List<String> rankLetters(AppLocalizations l10n) => [
  for (final rank in _rankKeys) l10n.klondikeRankLetter(rank),
];

/// What a screen reader says for each face-up card, by card number: "seven of hearts".
List<String> cardNames(AppLocalizations l10n) => [
  for (var card = 0; card < 52; card++)
    l10n.klondikeCardName(
      l10n.klondikeRankName(_rankKeys[rankOf(card)]),
      l10n.klondikeSuitName(_suitKeys[suitOf(card)]),
    ),
];

/// What a screen reader says for each empty place, by pile number: "stock", "waste", "clubs
/// foundation" …, "empty column".
List<String> slotNames(AppLocalizations l10n) => [
  l10n.klondikeStock,
  l10n.klondikeWaste,
  for (final suit in _suitKeys)
    l10n.klondikeFoundation(l10n.klondikeSuitName(suit)),
  for (var c = 0; c < 7; c++) l10n.klondikeEmptyColumn,
];
