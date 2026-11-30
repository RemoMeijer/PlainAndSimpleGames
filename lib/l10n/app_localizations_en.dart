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
  String get shellPromise =>
      'No ads. No tracking. No network. Your progress stays on this device.';

  @override
  String get shellInDevelopment => 'In development';

  @override
  String get klondikeTitle => 'Solitaire';

  @override
  String get klondikeNewGame => 'New game';

  @override
  String get klondikeUndo => 'Undo';

  @override
  String get klondikeRedo => 'Redo';

  @override
  String get klondikeRestart => 'Restart';

  @override
  String klondikeMoves(int count) {
    return 'Moves: $count';
  }

  @override
  String get klondikeAbandonTitle => 'Start a new game?';

  @override
  String get klondikeAbandonMessage =>
      'This game isn\'t finished. It will count as lost.';

  @override
  String get klondikeWon => 'You won!';

  @override
  String get klondikeStock => 'stock';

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
}
