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
  String get shellComingSoon => 'Coming soon';

  @override
  String shellComingSoonGame(String title) {
    return '$title, coming soon';
  }

  @override
  String get shellPromise => 'No ads · No tracking · No network';

  @override
  String get shellAbout => 'About';

  @override
  String get shellAboutPrivacyHeading => 'Privacy';

  @override
  String get shellAboutPrivacy =>
      'No ads, no tracking, no accounts, no network. Your games and stats stay on this device.';

  @override
  String get shellAboutLicenceHeading => 'Licence';

  @override
  String get shellAboutLicence =>
      'Free software under the GNU GPL v3 or later, with an App Store exception.';

  @override
  String get shellAboutSourceHeading => 'Source code';

  @override
  String get shellAboutLicences => 'Licences';

  @override
  String get shellLicencesPoweredBy => 'Powered by Flutter';

  @override
  String get shellAboutClose => 'Close';

  @override
  String get sudokuTitle => 'Sudoku';

  @override
  String get sudokuUndo => 'Undo';

  @override
  String get sudokuNewGame => 'New game';

  @override
  String get sudokuPen => 'Write';

  @override
  String get sudokuPencil => 'Note';

  @override
  String get sudokuPenLabel => 'Write numbers';

  @override
  String get sudokuPencilLabel => 'Write notes';

  @override
  String get sudokuCellFirst => 'Cell';

  @override
  String get sudokuNumberFirst => 'Number';

  @override
  String get sudokuCellFirstLabel => 'Cell first';

  @override
  String get sudokuNumberFirstLabel => 'Number first';

  @override
  String get sudokuErase => 'Erase';

  @override
  String sudokuKey(int number) {
    return '$number';
  }

  @override
  String sudokuKeyDone(int number) {
    return '$number, all nine placed';
  }

  @override
  String sudokuCell(int row, int column, String content) {
    return 'Row $row, column $column: $content';
  }

  @override
  String sudokuCellGiven(int number) {
    return '$number, given';
  }

  @override
  String sudokuCellPlaced(int number) {
    return '$number';
  }

  @override
  String get sudokuCellEmpty => 'empty';

  @override
  String sudokuCellNotes(String notes) {
    return 'empty, notes $notes';
  }

  @override
  String sudokuCellClashes(String content) {
    return '$content, clashes';
  }

  @override
  String get sudokuSettingLevel => 'Level';

  @override
  String get sudokuEasy => 'Easy';

  @override
  String get sudokuMedium => 'Medium';

  @override
  String get sudokuHard => 'Hard';

  @override
  String sudokuLevelLabel(String level) {
    return 'Level: $level';
  }

  @override
  String get sudokuResetMessage =>
      'Played, won and best times of every level go back to zero.';

  @override
  String get sudokuWon => 'Well played';

  @override
  String get sudokuWinTime => 'Time';

  @override
  String get sudokuWinLevel => 'Level';

  @override
  String get sudokuCoverSubtitle => 'Classic · 9 × 9';

  @override
  String get sudokuCoverPlayers => '1 player';

  @override
  String get klondikeTitle => 'Solitaire';

  @override
  String get klondikeCoverSubtitle => 'Klondike · Draw one';

  @override
  String get klondikeCoverSubtitleDrawThree => 'Klondike · Draw three';

  @override
  String get klondikeCoverPlayers => '1 player';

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
  String get klondikeResetMessage =>
      'Played, won and best times of both draw modes go back to zero.';

  @override
  String get klondikeWon => 'Well played';

  @override
  String get klondikeWinMoves => 'Moves';

  @override
  String get klondikeWinTime => 'Time';

  @override
  String get klondikeSettingDraw => 'Draw';

  @override
  String get klondikeStatsDraw1 => 'Draw 1';

  @override
  String get klondikeStatsDraw3 => 'Draw 3';

  @override
  String get klondikeDrawOne => '1';

  @override
  String get klondikeDrawThree => '3';

  @override
  String get klondikeDrawOneCard => 'Draw 1 card';

  @override
  String get klondikeDrawThreeCards => 'Draw 3 cards';

  @override
  String get klondikeSettingDeck => 'Deck';

  @override
  String get klondikeDeckLeft => 'Left';

  @override
  String get klondikeDeckRight => 'Right';

  @override
  String get klondikeDeckLeftLabel => 'Deck on the left';

  @override
  String get klondikeDeckRightLabel => 'Deck on the right';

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
  String minesCell(int row, int column, String state) {
    return 'Row $row, column $column: $state';
  }

  @override
  String minesCellState(String state) {
    String _temp0 = intl.Intl.selectLogic(state, {
      'closed': 'closed',
      'flag': 'flag',
      'empty': 'empty',
      'mine': 'mine',
      'exploded': 'mine, went off',
      'wrongFlag': 'flag, no mine',
      'other': '',
    });
    return '$_temp0';
  }

  @override
  String minesCellCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count mines next to it',
      one: '1 mine next to it',
    );
    return '$_temp0';
  }

  @override
  String get minesTitle => 'Minesweeper';

  @override
  String get minesCoverSubtitle => 'Classic · No guessing';

  @override
  String get minesCoverPlayers => '1 player';

  @override
  String minesStatus(int count, String time) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count mines left',
      one: '1 mine left',
    );
    return '$_temp0 · $time';
  }

  @override
  String get minesNewGame => 'New game';

  @override
  String get minesFlagMode => 'Flag';

  @override
  String get minesFlagModeLabel => 'Flag mode';

  @override
  String get minesResetMessage =>
      'Played, won and best times of every board go back to zero.';

  @override
  String get minesSettingBoard => 'Board';

  @override
  String get minesEasy => 'Easy';

  @override
  String get minesMedium => 'Medium';

  @override
  String get minesHard => 'Hard';

  @override
  String get minesExpert => 'Expert';

  @override
  String get minesCustom => 'Custom';

  @override
  String minesPresetLabel(String name, int width, int height, int mines) {
    return '$name: $width by $height, $mines mines';
  }

  @override
  String minesBoardLabel(String name) {
    return 'Board: $name. Choose another';
  }

  @override
  String get minesSettingNoGuess => 'No guessing';

  @override
  String get minesNoGuessOn => 'No guessing on';

  @override
  String get minesNoGuessOff => 'No guessing off';

  @override
  String get minesWidth => 'Width';

  @override
  String get minesHeight => 'Height';

  @override
  String get minesMines => 'Mines';

  @override
  String minesLess(String what) {
    return 'Less: $what';
  }

  @override
  String minesMore(String what) {
    return 'More: $what';
  }

  @override
  String get minesCustomDone => 'Apply';

  @override
  String get minesWaitQuestion => 'Making a fair board';

  @override
  String get minesWaitMessage => 'One you can solve without guessing.';

  @override
  String get minesWaitSlowMessage =>
      'One you can solve without guessing. Big boards with many mines take longer; fewer mines are faster.';

  @override
  String get minesPlayWithoutCheck => 'Skip check';

  @override
  String get minesWon => 'Well played';

  @override
  String get minesWinTime => 'Time';

  @override
  String minesWinSize(int width, int height) {
    return '$width × $height';
  }

  @override
  String minesWinMines(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count mines',
      one: '1 mine',
    );
    return '$_temp0';
  }

  @override
  String chessFile(String file) {
    String _temp0 = intl.Intl.selectLogic(file, {
      'a': 'a',
      'b': 'b',
      'c': 'c',
      'd': 'd',
      'e': 'e',
      'f': 'f',
      'g': 'g',
      'h': 'h',
      'other': '',
    });
    return '$_temp0';
  }

  @override
  String chessPiece(String piece) {
    String _temp0 = intl.Intl.selectLogic(piece, {
      'whitePawn': 'white pawn',
      'whiteKnight': 'white knight',
      'whiteBishop': 'white bishop',
      'whiteRook': 'white rook',
      'whiteQueen': 'white queen',
      'whiteKing': 'white king',
      'blackPawn': 'black pawn',
      'blackKnight': 'black knight',
      'blackBishop': 'black bishop',
      'blackRook': 'black rook',
      'blackQueen': 'black queen',
      'blackKing': 'black king',
      'empty': 'empty',
      'other': '',
    });
    return '$_temp0';
  }

  @override
  String chessSquare(String file, int rank, String content, String mark) {
    String _temp0 = intl.Intl.selectLogic(mark, {
      'check': ', in check',
      'move': ', can move here',
      'capture': ', can capture',
      'other': '',
    });
    return '$file$rank, $content$_temp0';
  }

  @override
  String get chessPromoteTo => 'Promote to';

  @override
  String chessPromotionPiece(String piece) {
    String _temp0 = intl.Intl.selectLogic(piece, {
      'queen': 'Queen',
      'rook': 'Rook',
      'bishop': 'Bishop',
      'knight': 'Knight',
      'other': '',
    });
    return '$_temp0';
  }

  @override
  String get chessTitle => 'Chess';

  @override
  String get chessUndo => 'Undo';

  @override
  String get chessNewGame => 'New game';

  @override
  String get chessTwoPlayers => '2 players';

  @override
  String get chessBot => 'Bot';

  @override
  String get chessYou => 'You';

  @override
  String get chessWhite => 'White';

  @override
  String get chessBlack => 'Black';

  @override
  String chessLevelLabel(int level) {
    return 'Level $level';
  }

  @override
  String chessLevelNumber(int level) {
    return '$level';
  }

  @override
  String chessLevelButton(int level) {
    return 'Level $level. Choose another';
  }

  @override
  String get chessLevelLower => 'Lower level';

  @override
  String get chessLevelHigher => 'Higher level';

  @override
  String get chessLevelApply => 'Apply';

  @override
  String get chessSettingOpponent => 'Opponent';

  @override
  String get chessOpponentBotLabel => 'Opponent: bot';

  @override
  String get chessOpponentTwoLabel => 'Opponent: 2 players';

  @override
  String get chessSettingLevel => 'Level';

  @override
  String get chessSettingSide => 'Your side';

  @override
  String get chessSideRandom => 'Random';

  @override
  String get chessSideWhiteLabel => 'Your side: white';

  @override
  String get chessSideBlackLabel => 'Your side: black';

  @override
  String get chessSideRandomLabel => 'Your side: random';

  @override
  String chessAhead(int points) {
    return '+$points';
  }

  @override
  String chessSideLabel(String side, String pieces, int ahead) {
    String _temp0 = intl.Intl.pluralLogic(
      ahead,
      locale: localeName,
      other: ', $ahead points ahead',
      one: ', 1 point ahead',
      zero: '',
    );
    return '$side: captured $pieces$_temp0';
  }

  @override
  String get chessCapturedNothing => 'nothing';

  @override
  String chessCapturedQueens(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count queens',
      one: 'a queen',
    );
    return '$_temp0';
  }

  @override
  String chessCapturedRooks(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count rooks',
      one: 'a rook',
    );
    return '$_temp0';
  }

  @override
  String chessCapturedBishops(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count bishops',
      one: 'a bishop',
    );
    return '$_temp0';
  }

  @override
  String chessCapturedKnights(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count knights',
      one: 'a knight',
    );
    return '$_temp0';
  }

  @override
  String chessCapturedPawns(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count pawns',
      one: 'a pawn',
    );
    return '$_temp0';
  }

  @override
  String get chessThinking => 'Bot is thinking';

  @override
  String get chessMoves => 'Moves';

  @override
  String chessMoveNumber(int number) {
    return '$number';
  }

  @override
  String chessPieceLetter(String piece) {
    String _temp0 = intl.Intl.selectLogic(piece, {
      'knight': 'N',
      'bishop': 'B',
      'rook': 'R',
      'queen': 'Q',
      'king': 'K',
      'other': '',
    });
    return '$_temp0';
  }

  @override
  String chessMoveText(
    String piece,
    String from,
    String takes,
    String square,
    String promotion,
    String mark,
  ) {
    String _temp0 = intl.Intl.selectLogic(takes, {'true': 'x', 'other': ''});
    String _temp1 = intl.Intl.selectLogic(promotion, {
      'none': '',
      'other': '=$promotion',
    });
    String _temp2 = intl.Intl.selectLogic(mark, {
      'check': '+',
      'checkmate': '#',
      'other': '',
    });
    return '$piece$from$_temp0$square$_temp1$_temp2';
  }

  @override
  String chessCastlingText(String way, String mark) {
    String _temp0 = intl.Intl.selectLogic(way, {
      'short': 'O-O',
      'long': 'O-O-O',
      'other': '',
    });
    String _temp1 = intl.Intl.selectLogic(mark, {
      'check': '+',
      'checkmate': '#',
      'other': '',
    });
    return '$_temp0$_temp1';
  }

  @override
  String chessMoveLabel(
    int number,
    String side,
    String piece,
    String from,
    String takes,
    String square,
    String promotion,
    String mark,
  ) {
    String _temp0 = intl.Intl.selectLogic(side, {
      'white': 'white',
      'black': 'black',
      'other': '',
    });
    String _temp1 = intl.Intl.selectLogic(piece, {
      'pawn': 'pawn',
      'knight': 'knight',
      'bishop': 'bishop',
      'rook': 'rook',
      'queen': 'queen',
      'king': 'king',
      'other': '',
    });
    String _temp2 = intl.Intl.selectLogic(takes, {
      'true': 'takes',
      'other': 'to',
    });
    String _temp3 = intl.Intl.selectLogic(promotion, {
      'knight': ', becomes a knight',
      'bishop': ', becomes a bishop',
      'rook': ', becomes a rook',
      'queen': ', becomes a queen',
      'other': '',
    });
    String _temp4 = intl.Intl.selectLogic(mark, {
      'check': ', check',
      'checkmate': ', checkmate',
      'other': '',
    });
    return '$number, $_temp0: $_temp1 $from $_temp2 $square$_temp3$_temp4';
  }

  @override
  String chessCastlingLabel(int number, String side, String way, String mark) {
    String _temp0 = intl.Intl.selectLogic(side, {
      'white': 'white',
      'black': 'black',
      'other': '',
    });
    String _temp1 = intl.Intl.selectLogic(way, {
      'short': 'king side',
      'long': 'queen side',
      'other': '',
    });
    String _temp2 = intl.Intl.selectLogic(mark, {
      'check': ', check',
      'checkmate': ', checkmate',
      'other': '',
    });
    return '$number, $_temp0: castles $_temp1$_temp2';
  }

  @override
  String chessEnd(String end) {
    String _temp0 = intl.Intl.selectLogic(end, {
      'checkmate': 'Checkmate',
      'stalemate': 'Stalemate',
      'repetition': 'Repetition',
      'fiftyMoves': 'Fifty moves',
      'notEnoughPieces': 'Not enough pieces',
      'other': '',
    });
    return '$_temp0';
  }

  @override
  String chessResult(String result) {
    String _temp0 = intl.Intl.selectLogic(result, {
      'won': 'You won',
      'lost': 'You lost',
      'drawn': 'Draw',
      'white': 'White wins',
      'black': 'Black wins',
      'other': '',
    });
    return '$_temp0';
  }

  @override
  String get chessWinMoves => 'Moves';

  @override
  String get chessResetMessage =>
      'Played, won and drawn games of every level go back to zero.';

  @override
  String get chessCoverSubtitle => 'Classic · 10 levels';

  @override
  String get chessCoverPlayers => '1–2 players';

  @override
  String get sessionLoadFailed =>
      'This game could not be opened. Its save is kept.';

  @override
  String get shellStartupFailed =>
      'The app could not open its storage. Please restart it.';

  @override
  String get sessionHome => 'Home';

  @override
  String get sessionSettings => 'Settings';

  @override
  String get sessionSettingSound => 'Sound';

  @override
  String get sessionOn => 'On';

  @override
  String get sessionOff => 'Off';

  @override
  String get sessionSoundOn => 'Sound on';

  @override
  String get sessionSoundOff => 'Sound off';

  @override
  String get sessionSettingLook => 'Look';

  @override
  String get sessionLookDay => 'Day';

  @override
  String get sessionLookNight => 'Night';

  @override
  String get sessionLookHint => 'Tap the chosen one again to follow the system';

  @override
  String get sessionLookDayLabel => 'Look: day';

  @override
  String get sessionLookNightLabel => 'Look: night';

  @override
  String get sessionOptionsTitle => 'Start a new game with these settings?';

  @override
  String get sessionOptionsMessage =>
      'This game isn\'t finished. It will count as lost. Or keep playing: the new settings start with your next game.';

  @override
  String get sessionOptionsMessageUncounted =>
      'This game isn\'t finished. Or keep playing: the new settings start with your next game.';

  @override
  String get sessionAbandonTitle => 'Start a new game?';

  @override
  String get sessionAbandonMessage =>
      'This game isn\'t finished. It will count as lost.';

  @override
  String get sessionAbandonMessageUncounted => 'This game isn\'t finished.';

  @override
  String get sessionCancel => 'Cancel';

  @override
  String get sessionReset => 'Reset';

  @override
  String get sessionResetStats => 'Reset statistics';

  @override
  String get sessionResetTitle => 'Reset statistics?';

  @override
  String sessionClock(int minutes, String seconds) {
    return '$minutes:$seconds';
  }

  @override
  String get sessionStatistics => 'Statistics';

  @override
  String get sessionStatsPlayed => 'Played';

  @override
  String get sessionStatsWon => 'Won';

  @override
  String get sessionStatsDrawn => 'Drawn';

  @override
  String get sessionStatsWinRate => 'Win rate';

  @override
  String get sessionStatsBestTime => 'Best time';

  @override
  String sessionStatsPercent(int percent) {
    return '$percent%';
  }

  @override
  String get sessionStatsNone => '–';

  @override
  String get sessionStatsClose => 'Close';
}
