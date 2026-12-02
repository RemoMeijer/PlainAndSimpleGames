// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get shellAppTitle => 'Plain & Simple Games';

  @override
  String get shellNoGames => 'The first game is on its way.';

  @override
  String get shellWordmark => 'Plain & Simple';

  @override
  String get shellWordmarkGames => 'Games';

  @override
  String get shellPlay => 'Play';

  @override
  String shellPlayGame(String title) {
    return 'Play $title';
  }

  @override
  String shellCoverLabel(String title, String subtitle) {
    return '$title, $subtitle';
  }

  @override
  String shellCoverNumber(int number) {
    return 'Nº $number';
  }

  @override
  String shellPage(int page, int count) {
    return 'Cover $page of $count';
  }

  @override
  String get shellPromise => 'No ads · No tracking · No network';

  @override
  String get klondikeTitle => 'Solitaire';

  @override
  String get klondikeCoverSubtitle => 'Klondike · Draw one';

  @override
  String get klondikeCoverPlayers => '1 player';

  @override
  String get klondikeHome => 'Home';

  @override
  String get klondikeDealAgain => 'Deal again';

  @override
  String get klondikeUndo => 'Undo';

  @override
  String klondikeMoves(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count moves',
      one: '1 move',
    );
    return '$_temp0';
  }

  @override
  String get klondikeAbandonTitle => 'Start a new game?';

  @override
  String get klondikeAbandonMessage =>
      'This game isn\'t finished. It will count as lost.';

  @override
  String get klondikeWon => 'Well played';

  @override
  String get klondikeWinMoves => 'Moves';

  @override
  String get klondikeWinTime => 'Time';

  @override
  String klondikeWinClock(int minutes, String seconds) {
    return '$minutes:$seconds';
  }

  @override
  String get klondikeSettings => 'Settings';

  @override
  String get klondikeSettingDraw => 'Draw';

  @override
  String get klondikeDrawOne => '1';

  @override
  String get klondikeDrawThree => '3';

  @override
  String get klondikeDrawOneCard => 'Draw 1 card, from the next game';

  @override
  String get klondikeDrawThreeCards => 'Draw 3 cards, from the next game';

  @override
  String get klondikeSettingSound => 'Sound';

  @override
  String get klondikeOn => 'On';

  @override
  String get klondikeOff => 'Off';

  @override
  String get klondikeSoundOn => 'Sound on';

  @override
  String get klondikeSoundOff => 'Sound off';

  @override
  String get klondikeStock => 'stock';

  @override
  String get klondikeWaste => 'waste';

  @override
  String klondikeFoundation(String suit) {
    return '$suit foundation';
  }

  @override
  String get klondikeEmptyColumn => 'empty column';

  @override
  String klondikeAnnounceMovedOnto(String cards, String target) {
    return '$cards onto $target';
  }

  @override
  String klondikeAnnounceMovedToEmpty(String cards) {
    return '$cards to an empty column';
  }

  @override
  String klondikeAnnounceRun(String card, int others) {
    String _temp0 = intl.Intl.pluralLogic(
      others,
      locale: localeName,
      other: 'the $others cards on it',
      one: 'the card on it',
    );
    return '$card and $_temp0';
  }

  @override
  String klondikeAnnounceToFoundation(String card) {
    return '$card to the foundation';
  }

  @override
  String klondikeAnnounceFlipped(String card) {
    return 'Turned up: $card';
  }

  @override
  String klondikeAnnounceDrew(String card) {
    return 'Drew $card';
  }

  @override
  String get klondikeAnnounceRecycled => 'Waste back to the stock';

  @override
  String get klondikeAnnounceWon => 'You won';

  @override
  String klondikeAnnounceJoin(String first, String second) {
    return '$first. $second';
  }

  @override
  String get klondikeAnnounceUndone => 'Undone';

  @override
  String get klondikeAnnounceNewDeal => 'New deal';

  @override
  String get klondikeAnnounceCant => 'Can\'t move that';

  @override
  String get klondikeFaceDown => 'face-down card';

  @override
  String klondikeCardName(String rank, String suit) {
    return '$rank of $suit';
  }

  @override
  String klondikeRankName(String rank) {
    String _temp0 = intl.Intl.selectLogic(rank, {
      'ace': 'ace',
      'two': 'two',
      'three': 'three',
      'four': 'four',
      'five': 'five',
      'six': 'six',
      'seven': 'seven',
      'eight': 'eight',
      'nine': 'nine',
      'ten': 'ten',
      'jack': 'jack',
      'queen': 'queen',
      'king': 'king',
      'other': '',
    });
    return '$_temp0';
  }

  @override
  String klondikeSuitName(String suit) {
    String _temp0 = intl.Intl.selectLogic(suit, {
      'clubs': 'clubs',
      'diamonds': 'diamonds',
      'hearts': 'hearts',
      'spades': 'spades',
      'other': '',
    });
    return '$_temp0';
  }

  @override
  String klondikeRankLetter(String rank) {
    String _temp0 = intl.Intl.selectLogic(rank, {
      'ace': 'A',
      'two': '2',
      'three': '3',
      'four': '4',
      'five': '5',
      'six': '6',
      'seven': '7',
      'eight': '8',
      'nine': '9',
      'ten': '10',
      'jack': 'J',
      'queen': 'Q',
      'king': 'K',
      'other': '',
    });
    return '$_temp0';
  }

  @override
  String get sessionLoadFailed =>
      'This game could not be opened. Its save is kept.';

  @override
  String get sessionHome => 'Home';
}
