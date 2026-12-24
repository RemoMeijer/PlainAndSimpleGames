import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_en.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations)!;
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[Locale('en')];

  /// The app's name: the task title, and what a screen reader says for the wordmark at the top of the home screen.
  ///
  /// In en, this message translates to:
  /// **'Plain & Simple Games'**
  String get shellAppTitle;

  /// Shown on the home screen while no game is available yet.
  ///
  /// In en, this message translates to:
  /// **'The first game is on its way.'**
  String get shellNoGames;

  /// First line of the wordmark at the top of the home screen, shown in spaced capitals.
  ///
  /// In en, this message translates to:
  /// **'Plain & Simple'**
  String get shellWordmark;

  /// Second, smaller line of the wordmark at the top of the home screen, shown in spaced capitals.
  ///
  /// In en, this message translates to:
  /// **'Games'**
  String get shellWordmarkGames;

  /// The big button under the game covers on the home screen, shown in spaced capitals: opens the game whose cover is shown.
  ///
  /// In en, this message translates to:
  /// **'Play'**
  String get shellPlay;

  /// What a screen reader says for the Play button on the home screen. The placeholder is the title of the game whose cover is shown.
  ///
  /// In en, this message translates to:
  /// **'Play {title}'**
  String shellPlayGame(String title);

  /// What a screen reader says for a game's cover on the home screen; tapping the cover opens the game. The placeholders are the game's title and its cover subtitle.
  ///
  /// In en, this message translates to:
  /// **'{title}, {subtitle}'**
  String shellCoverLabel(String title, String subtitle);

  /// Tag at the top left of a game's cover on the home screen: the game's number in the collection, shown in spaced capitals.
  ///
  /// In en, this message translates to:
  /// **'Nº {number}'**
  String shellCoverNumber(int number);

  /// What a screen reader says for one of the page dots under the game covers on the home screen; tapping a dot shows that cover.
  ///
  /// In en, this message translates to:
  /// **'Cover {page} of {count}'**
  String shellPage(int page, int count);

  /// Quiet label under the home screen's covers, in place of the Play button, when the cover shown is a game that is not out yet.
  ///
  /// In en, this message translates to:
  /// **'Coming soon'**
  String get shellComingSoon;

  /// Screen-reader label of the cover of a game that is not out yet, on the home screen.
  ///
  /// In en, this message translates to:
  /// **'{title}, coming soon'**
  String shellComingSoonGame(String title);

  /// The promise at the bottom of the home screen, shown in spaced capitals. Keep it short: one line on a small phone.
  ///
  /// In en, this message translates to:
  /// **'No ads · No tracking · No network'**
  String get shellPromise;

  /// Label and screen-reader label of the quiet chip on the home screen, above the promise, that opens the about page. Shown in spaced capitals.
  ///
  /// In en, this message translates to:
  /// **'About'**
  String get shellAbout;

  /// Heading on the about page above the privacy promise, shown in spaced capitals.
  ///
  /// In en, this message translates to:
  /// **'Privacy'**
  String get shellAboutPrivacyHeading;

  /// The privacy promise on the about page, in sentences.
  ///
  /// In en, this message translates to:
  /// **'No ads, no tracking, no accounts, no network. Your games and stats stay on this device.'**
  String get shellAboutPrivacy;

  /// Heading on the about page above the licence line, shown in spaced capitals.
  ///
  /// In en, this message translates to:
  /// **'Licence'**
  String get shellAboutLicenceHeading;

  /// The licence of the app on the about page. The exception is the additional permission in LICENSE-EXCEPTION.
  ///
  /// In en, this message translates to:
  /// **'Free software under the GNU GPL v3 or later, with an App Store exception.'**
  String get shellAboutLicence;

  /// Heading on the about page above the address of the source code, shown in spaced capitals.
  ///
  /// In en, this message translates to:
  /// **'Source code'**
  String get shellAboutSourceHeading;

  /// Chip on the about page that opens the list of the licences of the font and the packages the app uses.
  ///
  /// In en, this message translates to:
  /// **'Licences'**
  String get shellAboutLicences;

  /// Under the app's name at the top of the licence list on wide screens, as Flutter's own licence page shows it. Flutter is the toolkit the app is built with; keep the name.
  ///
  /// In en, this message translates to:
  /// **'Powered by Flutter'**
  String get shellLicencesPoweredBy;

  /// Chip on the about page that closes it and returns to the home screen.
  ///
  /// In en, this message translates to:
  /// **'Close'**
  String get shellAboutClose;

  /// The name of the game Sudoku: on its home cover, the game screen's title (in capitals), the caption of its win, statistics and question cards.
  ///
  /// In en, this message translates to:
  /// **'Sudoku'**
  String get sudokuTitle;

  /// Sudoku's Undo chip: its screen-reader label, and its visible label (in capitals).
  ///
  /// In en, this message translates to:
  /// **'Undo'**
  String get sudokuUndo;

  /// Sudoku's chip that starts a new game: its screen-reader label, its visible label (in capitals), and the action on the win card and the question cards.
  ///
  /// In en, this message translates to:
  /// **'New game'**
  String get sudokuNewGame;

  /// Visible half of Sudoku's Pen | Pencil chip (shown in capitals, kept short): a number key writes the number.
  ///
  /// In en, this message translates to:
  /// **'Write'**
  String get sudokuPen;

  /// Visible half of Sudoku's Pen | Pencil chip (shown in capitals, kept short): a number key toggles a pencil mark (a note).
  ///
  /// In en, this message translates to:
  /// **'Note'**
  String get sudokuPencil;

  /// Screen-reader label of the Pen half of Sudoku's Pen | Pencil chip.
  ///
  /// In en, this message translates to:
  /// **'Write numbers'**
  String get sudokuPenLabel;

  /// Screen-reader label of the Pencil half of Sudoku's Pen | Pencil chip.
  ///
  /// In en, this message translates to:
  /// **'Write notes'**
  String get sudokuPencilLabel;

  /// Visible half of Sudoku's input chip (shown in capitals, kept short): Cell first, tap a cell, then a number.
  ///
  /// In en, this message translates to:
  /// **'Cell'**
  String get sudokuCellFirst;

  /// Visible half of Sudoku's input chip (shown in capitals, kept short): Number first, tap a number, then cells.
  ///
  /// In en, this message translates to:
  /// **'Number'**
  String get sudokuNumberFirst;

  /// Screen-reader label of the Cell first half of Sudoku's input chip: tap a cell, then a number.
  ///
  /// In en, this message translates to:
  /// **'Cell first'**
  String get sudokuCellFirstLabel;

  /// Screen-reader label of the Number first half of Sudoku's input chip: tap a number, then cells.
  ///
  /// In en, this message translates to:
  /// **'Number first'**
  String get sudokuNumberFirstLabel;

  /// Sudoku's number pad key that empties a cell (shown in capitals) and its screen-reader label.
  ///
  /// In en, this message translates to:
  /// **'Erase'**
  String get sudokuErase;

  /// Screen-reader label of a Sudoku number pad key, 1 to 9.
  ///
  /// In en, this message translates to:
  /// **'{number}'**
  String sudokuKey(int number);

  /// Screen-reader label of a Sudoku number pad key whose number is on the board nine times (the key looks faint but still works).
  ///
  /// In en, this message translates to:
  /// **'{number}, all nine placed'**
  String sudokuKeyDone(int number);

  /// Screen-reader label of one Sudoku cell: its row and column (counted from 1, top left) and what is in it, one of the sudokuCell… phrases.
  ///
  /// In en, this message translates to:
  /// **'Row {row}, column {column}: {content}'**
  String sudokuCell(int row, int column, String content);

  /// What a Sudoku cell holds, for sudokuCell: a printed number of the puzzle.
  ///
  /// In en, this message translates to:
  /// **'{number}, given'**
  String sudokuCellGiven(int number);

  /// What a Sudoku cell holds, for sudokuCell: a number the player wrote.
  ///
  /// In en, this message translates to:
  /// **'{number}'**
  String sudokuCellPlaced(int number);

  /// What a Sudoku cell holds, for sudokuCell: nothing.
  ///
  /// In en, this message translates to:
  /// **'empty'**
  String get sudokuCellEmpty;

  /// What a Sudoku cell holds, for sudokuCell: no number, and pencil marks, listed like "1, 4, 7".
  ///
  /// In en, this message translates to:
  /// **'empty, notes {notes}'**
  String sudokuCellNotes(String notes);

  /// For sudokuCell: a number (sudokuCellGiven or sudokuCellPlaced) that is also in its row, column or box.
  ///
  /// In en, this message translates to:
  /// **'{content}, clashes'**
  String sudokuCellClashes(String content);

  /// Row label in Sudoku's settings menu (shown in capitals): how hard the puzzles are.
  ///
  /// In en, this message translates to:
  /// **'Level'**
  String get sudokuSettingLevel;

  /// Sudoku level: a choice in the settings menu, the line under the screen's title, a statistics heading and the win card (in capitals in most places).
  ///
  /// In en, this message translates to:
  /// **'Easy'**
  String get sudokuEasy;

  /// Sudoku level, as sudokuEasy.
  ///
  /// In en, this message translates to:
  /// **'Medium'**
  String get sudokuMedium;

  /// Sudoku level, as sudokuEasy.
  ///
  /// In en, this message translates to:
  /// **'Hard'**
  String get sudokuHard;

  /// Screen-reader label of a choice in the Level row of Sudoku's settings menu; level is sudokuEasy, sudokuMedium or sudokuHard.
  ///
  /// In en, this message translates to:
  /// **'Level: {level}'**
  String sudokuLevelLabel(String level);

  /// The message on Sudoku's question card that asks whether to reset its statistics.
  ///
  /// In en, this message translates to:
  /// **'Played, won and best times of every level go back to zero.'**
  String get sudokuResetMessage;

  /// Headline of Sudoku's win card, in sentence case.
  ///
  /// In en, this message translates to:
  /// **'Well played'**
  String get sudokuWon;

  /// Label under the time on Sudoku's win card (shown in capitals).
  ///
  /// In en, this message translates to:
  /// **'Time'**
  String get sudokuWinTime;

  /// Label under the level on Sudoku's win card (shown in capitals).
  ///
  /// In en, this message translates to:
  /// **'Level'**
  String get sudokuWinLevel;

  /// Subtitle on Sudoku's cover on the home screen, shown in spaced capitals: the kind of puzzle and its grid size.
  ///
  /// In en, this message translates to:
  /// **'Classic · 9 × 9'**
  String get sudokuCoverSubtitle;

  /// Tag at the top right of Sudoku's cover on the home screen, shown in spaced capitals: how many people play.
  ///
  /// In en, this message translates to:
  /// **'1 player'**
  String get sudokuCoverPlayers;

  /// The name of the game Klondike, as players know it: shown on the home screen and in the game's title bar.
  ///
  /// In en, this message translates to:
  /// **'Solitaire'**
  String get klondikeTitle;

  /// Subtitle on Solitaire's cover on the home screen, shown in spaced capitals: the variant and its draw mode, when new games draw one card.
  ///
  /// In en, this message translates to:
  /// **'Klondike · Draw one'**
  String get klondikeCoverSubtitle;

  /// Subtitle on Solitaire's cover on the home screen, shown in spaced capitals: the variant and its draw mode, when new games draw three cards.
  ///
  /// In en, this message translates to:
  /// **'Klondike · Draw three'**
  String get klondikeCoverSubtitleDrawThree;

  /// Tag at the top right of Solitaire's cover on the home screen, shown in spaced capitals: how many people play.
  ///
  /// In en, this message translates to:
  /// **'1 player'**
  String get klondikeCoverPlayers;

  /// Chip at the bottom right of the game screen, the confirmation's button and the win card's button: deals a new game. Shown in capitals on the chips.
  ///
  /// In en, this message translates to:
  /// **'Deal again'**
  String get klondikeDealAgain;

  /// Chip at the bottom left of the game screen, shown in capitals: takes back the last move, together with the moves to the foundations it set off.
  ///
  /// In en, this message translates to:
  /// **'Undo'**
  String get klondikeUndo;

  /// Under the screen's title: how many moves were played in this game, the automatic ones included. Shown in capitals.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 move} other{{count} moves}}'**
  String klondikeMoves(int count);

  /// Text of the question asked before Solitaire's statistics are reset.
  ///
  /// In en, this message translates to:
  /// **'Played, won and best times of both draw modes go back to zero.'**
  String get klondikeResetMessage;

  /// Headline of the card shown when every card is on the foundations, in sentence case.
  ///
  /// In en, this message translates to:
  /// **'Well played'**
  String get klondikeWon;

  /// Small label under the number of moves on the win card. Shown in capitals.
  ///
  /// In en, this message translates to:
  /// **'Moves'**
  String get klondikeWinMoves;

  /// Small label under the play time on the win card. Shown in capitals.
  ///
  /// In en, this message translates to:
  /// **'Time'**
  String get klondikeWinTime;

  /// Row label in the settings menu, shown in capitals: how many cards a tap on the stock turns over. Takes effect from the next game.
  ///
  /// In en, this message translates to:
  /// **'Draw'**
  String get klondikeSettingDraw;

  /// Heading of the statistics panel's block for games played with one card turned at a time, shown in capitals.
  ///
  /// In en, this message translates to:
  /// **'Draw 1'**
  String get klondikeStatsDraw1;

  /// Heading of the statistics panel's block for games played with three cards turned at a time, shown in capitals.
  ///
  /// In en, this message translates to:
  /// **'Draw 3'**
  String get klondikeStatsDraw3;

  /// Choice on the settings menu's Draw switch: one card at a time.
  ///
  /// In en, this message translates to:
  /// **'1'**
  String get klondikeDrawOne;

  /// Choice on the settings menu's Draw switch: three cards at a time.
  ///
  /// In en, this message translates to:
  /// **'3'**
  String get klondikeDrawThree;

  /// Screen-reader label of the Draw switch's choice klondikeDrawOne.
  ///
  /// In en, this message translates to:
  /// **'Draw 1 card'**
  String get klondikeDrawOneCard;

  /// Screen-reader label of the Draw switch's choice klondikeDrawThree.
  ///
  /// In en, this message translates to:
  /// **'Draw 3 cards'**
  String get klondikeDrawThreeCards;

  /// Row label in the settings menu, shown in capitals: on which side of the top row the stock and the turned-up cards lie; the four foundations take the other side. Applies at once.
  ///
  /// In en, this message translates to:
  /// **'Deck'**
  String get klondikeSettingDeck;

  /// Choice on the settings menu's Deck switch, shown in capitals: the stock at the left of the top row.
  ///
  /// In en, this message translates to:
  /// **'Left'**
  String get klondikeDeckLeft;

  /// Choice on the settings menu's Deck switch, shown in capitals: the stock at the right of the top row.
  ///
  /// In en, this message translates to:
  /// **'Right'**
  String get klondikeDeckRight;

  /// Screen-reader label of the Deck switch's choice klondikeDeckLeft.
  ///
  /// In en, this message translates to:
  /// **'Deck on the left'**
  String get klondikeDeckLeftLabel;

  /// Screen-reader label of the Deck switch's choice klondikeDeckRight.
  ///
  /// In en, this message translates to:
  /// **'Deck on the right'**
  String get klondikeDeckRightLabel;

  /// Screen-reader label of the stock, the face-down pile that is tapped to turn up cards.
  ///
  /// In en, this message translates to:
  /// **'stock'**
  String get klondikeStock;

  /// Screen-reader label of the empty waste, where cards drawn from the stock go.
  ///
  /// In en, this message translates to:
  /// **'waste'**
  String get klondikeWaste;

  /// Screen-reader label of an empty foundation, e.g. 'hearts foundation'. The placeholder is a klondikeSuitName.
  ///
  /// In en, this message translates to:
  /// **'{suit} foundation'**
  String klondikeFoundation(String suit);

  /// Screen-reader label of an empty column, where only a king may go.
  ///
  /// In en, this message translates to:
  /// **'empty column'**
  String get klondikeEmptyColumn;

  /// Screen-reader label of a card lying face down.
  ///
  /// In en, this message translates to:
  /// **'face-down card'**
  String get klondikeFaceDown;

  /// Screen-reader label of a face-up card, e.g. 'seven of hearts'. The placeholders are a klondikeRankName and a klondikeSuitName.
  ///
  /// In en, this message translates to:
  /// **'{rank} of {suit}'**
  String klondikeCardName(String rank, String suit);

  /// A card's rank as a word, for klondikeCardName. Translate each word; keep the keywords before the braces.
  ///
  /// In en, this message translates to:
  /// **'{rank, select, ace{ace} two{two} three{three} four{four} five{five} six{six} seven{seven} eight{eight} nine{nine} ten{ten} jack{jack} queen{queen} king{king} other{}}'**
  String klondikeRankName(String rank);

  /// A card's suit as a word, for klondikeCardName. Translate each word; keep the keywords before the braces.
  ///
  /// In en, this message translates to:
  /// **'{suit, select, clubs{clubs} diamonds{diamonds} hearts{hearts} spades{spades} other{}}'**
  String klondikeSuitName(String suit);

  /// The rank in a card's corner, at most two characters (German, for example, uses B, D and K for the court cards). Keep the keywords before the braces.
  ///
  /// In en, this message translates to:
  /// **'{rank, select, ace{A} two{2} three{3} four{4} five{5} six{6} seven{7} eight{8} nine{9} ten{10} jack{J} queen{Q} king{K} other{}}'**
  String klondikeRankLetter(String rank);

  /// Screen-reader label of one Minesweeper cell: its row and column as shown on screen (counted from 1, top left) and its state, a minesCellState or a minesCellCount.
  ///
  /// In en, this message translates to:
  /// **'Row {row}, column {column}: {state}'**
  String minesCell(int row, int column, String state);

  /// The state of a Minesweeper cell, for minesCell: closed, flagged, open with no mine next to it, a mine shown after a loss, the mine that lost the game, a flag that was wrong. Translate each phrase; keep the keywords before the braces.
  ///
  /// In en, this message translates to:
  /// **'{state, select, closed{closed} flag{flag} empty{empty} mine{mine} exploded{mine, went off} wrongFlag{flag, no mine} other{}}'**
  String minesCellState(String state);

  /// The state of an open Minesweeper cell that shows a number, for minesCell: how many of its neighbours hold a mine (1 to 8).
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 mine next to it} other{{count} mines next to it}}'**
  String minesCellCount(int count);

  /// The name of the game Minesweeper: shown on the home screen and in the game's title bar.
  ///
  /// In en, this message translates to:
  /// **'Minesweeper'**
  String get minesTitle;

  /// Subtitle on Minesweeper's cover on the home screen, shown in spaced capitals.
  ///
  /// In en, this message translates to:
  /// **'Classic · No guessing'**
  String get minesCoverSubtitle;

  /// Tag at the top right of Minesweeper's cover on the home screen, shown in spaced capitals: how many people play.
  ///
  /// In en, this message translates to:
  /// **'1 player'**
  String get minesCoverPlayers;

  /// Under the title of the Minesweeper screen: the mines not yet flagged (mines minus flags; may be below zero when too many flags are placed) and the play time, a sessionClock.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 mine left} other{{count} mines left}} · {time}'**
  String minesStatus(int count, String time);

  /// The chip that deals a new Minesweeper game (shown in capitals), and its screen-reader label. Asks first when a game is being played.
  ///
  /// In en, this message translates to:
  /// **'New game'**
  String get minesNewGame;

  /// The chip that switches taps between opening cells and placing flags (shown in capitals).
  ///
  /// In en, this message translates to:
  /// **'Flag'**
  String get minesFlagMode;

  /// Screen-reader label of the minesFlagMode chip; the screen reader adds whether it is on.
  ///
  /// In en, this message translates to:
  /// **'Flag mode'**
  String get minesFlagModeLabel;

  /// Body of the Reset statistics question on Minesweeper's statistics panel: what the reset wipes.
  ///
  /// In en, this message translates to:
  /// **'Played, won and best times of every board go back to zero.'**
  String get minesResetMessage;

  /// Label of the settings row that shows the board of new games, and the title of the card that picks it (shown in capitals).
  ///
  /// In en, this message translates to:
  /// **'Board'**
  String get minesSettingBoard;

  /// The 9 × 9 board with 10 mines: a chip on the board card and the settings (shown in capitals), and a heading in the statistics.
  ///
  /// In en, this message translates to:
  /// **'Easy'**
  String get minesEasy;

  /// The 16 × 16 board with 40 mines: a chip on the board card and the settings (shown in capitals), and a heading in the statistics.
  ///
  /// In en, this message translates to:
  /// **'Medium'**
  String get minesMedium;

  /// The 30 × 16 board with 99 mines: a chip on the board card and the settings (shown in capitals), and a heading in the statistics.
  ///
  /// In en, this message translates to:
  /// **'Hard'**
  String get minesHard;

  /// The 30 × 24 board with 150 mines: a chip on the board card and the settings (shown in capitals), and a heading in the statistics.
  ///
  /// In en, this message translates to:
  /// **'Expert'**
  String get minesExpert;

  /// A board of the player's own size: its name in the settings (shown in capitals) and a heading in the statistics.
  ///
  /// In en, this message translates to:
  /// **'Custom'**
  String get minesCustom;

  /// Screen-reader label of a preset chip on the board card; name is minesEasy, minesMedium, minesHard or minesExpert.
  ///
  /// In en, this message translates to:
  /// **'{name}: {width} by {height}, {mines} mines'**
  String minesPresetLabel(String name, int width, int height, int mines);

  /// Screen-reader label of the chip in the settings that shows the board of new games and opens the board card; name is minesEasy, minesMedium, minesHard, minesExpert or minesCustom.
  ///
  /// In en, this message translates to:
  /// **'Board: {name}. Choose another'**
  String minesBoardLabel(String name);

  /// Label of the settings row that turns the fair-board check on or off (shown in capitals): with it on, every board can be solved without guessing.
  ///
  /// In en, this message translates to:
  /// **'No guessing'**
  String get minesSettingNoGuess;

  /// Screen-reader label of the No guessing switch's On choice.
  ///
  /// In en, this message translates to:
  /// **'No guessing on'**
  String get minesNoGuessOn;

  /// Screen-reader label of the No guessing switch's Off choice.
  ///
  /// In en, this message translates to:
  /// **'No guessing off'**
  String get minesNoGuessOff;

  /// A row of the custom board picker (shown in capitals): how many cells across.
  ///
  /// In en, this message translates to:
  /// **'Width'**
  String get minesWidth;

  /// A row of the custom board picker (shown in capitals): how many cells down.
  ///
  /// In en, this message translates to:
  /// **'Height'**
  String get minesHeight;

  /// A row of the custom board picker (shown in capitals): how many mines.
  ///
  /// In en, this message translates to:
  /// **'Mines'**
  String get minesMines;

  /// Screen-reader label of the small minus chip left of a board card slider; what is minesWidth, minesHeight or minesMines.
  ///
  /// In en, this message translates to:
  /// **'Less: {what}'**
  String minesLess(String what);

  /// Screen-reader label of the small plus chip right of a board card slider; what is minesWidth, minesHeight or minesMines.
  ///
  /// In en, this message translates to:
  /// **'More: {what}'**
  String minesMore(String what);

  /// The custom board picker's action chip (shown in capitals): new games get this size.
  ///
  /// In en, this message translates to:
  /// **'Apply'**
  String get minesCustomDone;

  /// Heading of the card shown when making a board that can be solved without guessing takes more than half a second, after the first tap.
  ///
  /// In en, this message translates to:
  /// **'Making a fair board'**
  String get minesWaitQuestion;

  /// Body line of the minesWaitQuestion card.
  ///
  /// In en, this message translates to:
  /// **'One you can solve without guessing.'**
  String get minesWaitMessage;

  /// Body of the minesWaitQuestion card once the wait has lasted about 15 seconds: minesWaitMessage plus a hint.
  ///
  /// In en, this message translates to:
  /// **'One you can solve without guessing. Big boards with many mines take longer; fewer mines are faster.'**
  String get minesWaitSlowMessage;

  /// Action chip of the minesWaitQuestion card (shown in capitals): stops the search and deals this game at once, without the fair-board check (it may need a guess). The sheet calls it Play without check; kept short to fit the card's chip.
  ///
  /// In en, this message translates to:
  /// **'Skip check'**
  String get minesPlayWithoutCheck;

  /// Headline of the Minesweeper win card.
  ///
  /// In en, this message translates to:
  /// **'Well played'**
  String get minesWon;

  /// Label under the play time on the Minesweeper win card (shown in capitals).
  ///
  /// In en, this message translates to:
  /// **'Time'**
  String get minesWinTime;

  /// The board size on the Minesweeper win card, columns by rows.
  ///
  /// In en, this message translates to:
  /// **'{width} × {height}'**
  String minesWinSize(int width, int height);

  /// Label under minesWinSize on the Minesweeper win card (shown in capitals): the board's mines.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 mine} other{{count} mines}}'**
  String minesWinMines(int count);

  /// The letter of a file (column) of the chess board, a to h from White's left: printed under the board and used in square names (chessSquare). Keep the keywords before the braces; translate the letters only where chess notation in the language uses other ones.
  ///
  /// In en, this message translates to:
  /// **'{file, select, a{a} b{b} c{c} d{d} e{e} f{f} g{g} h{h} other{}}'**
  String chessFile(String file);

  /// What stands on a chess square, for chessSquare: a piece of either side, or nothing (empty). Translate each phrase; keep the keywords before the braces.
  ///
  /// In en, this message translates to:
  /// **'{piece, select, whitePawn{white pawn} whiteKnight{white knight} whiteBishop{white bishop} whiteRook{white rook} whiteQueen{white queen} whiteKing{white king} blackPawn{black pawn} blackKnight{black knight} blackBishop{black bishop} blackRook{black rook} blackQueen{black queen} blackKing{black king} empty{empty} other{}}'**
  String chessPiece(String piece);

  /// Screen-reader label of one square of the chess board, such as "e4, white knight", "e5, empty, can move here" or "g8, black king, in check": the file letter (chessFile), the rank 1 to 8, what stands there (chessPiece) and what is marked: a king in check, a square the selected piece may move to, or a piece it may capture. Keep the keywords before the braces.
  ///
  /// In en, this message translates to:
  /// **'{file}{rank}, {content}{mark, select, check{, in check} move{, can move here} capture{, can capture} other{}}'**
  String chessSquare(String file, int rank, String content, String mark);

  /// Caption of the small card that opens when a pawn reaches the last rank (shown in capitals), above the four pieces it may become.
  ///
  /// In en, this message translates to:
  /// **'Promote to'**
  String get chessPromoteTo;

  /// Screen-reader label of a choice on the promotion card: the piece the pawn becomes. Keep the keywords before the braces.
  ///
  /// In en, this message translates to:
  /// **'{piece, select, queen{Queen} rook{Rook} bishop{Bishop} knight{Knight} other{}}'**
  String chessPromotionPiece(String piece);

  /// The name of the game chess: on its home cover, the game screen's title (in capitals), and the caption of its statistics and question cards.
  ///
  /// In en, this message translates to:
  /// **'Chess'**
  String get chessTitle;

  /// The chess chip that takes back the last move (shown in capitals), and its screen-reader label. Against the bot it takes back the bot's reply and the player's move together.
  ///
  /// In en, this message translates to:
  /// **'Undo'**
  String get chessUndo;

  /// The chip that starts a new chess game (shown in capitals), and its screen-reader label; also the action of the result card and of the question asked before leaving a game being played.
  ///
  /// In en, this message translates to:
  /// **'New game'**
  String get chessNewGame;

  /// Two people playing chess on one phone: under the screen's title (in capitals) and as a choice of the Opponent setting.
  ///
  /// In en, this message translates to:
  /// **'2 players'**
  String get chessTwoPlayers;

  /// The computer the player plays chess against: a choice of the Opponent setting, and the name of the bot's row beside the board (in capitals).
  ///
  /// In en, this message translates to:
  /// **'Bot'**
  String get chessBot;

  /// The name of the player's row beside the chess board when playing against the bot (in capitals).
  ///
  /// In en, this message translates to:
  /// **'You'**
  String get chessYou;

  /// The white side in chess: a choice of the Your side setting, and the name of White's row beside the board between two players (in capitals).
  ///
  /// In en, this message translates to:
  /// **'White'**
  String get chessWhite;

  /// The black side in chess: a choice of the Your side setting, and the name of Black's row beside the board between two players (in capitals).
  ///
  /// In en, this message translates to:
  /// **'Black'**
  String get chessBlack;

  /// A bot level from 1 to 10: under the chess screen's title (in capitals), as a heading of the statistics panel, and what a screen reader says for the level slider.
  ///
  /// In en, this message translates to:
  /// **'Level {level}'**
  String chessLevelLabel(int level);

  /// The bot level alone, as a number: on the Level chip of the settings menu and big on the level card.
  ///
  /// In en, this message translates to:
  /// **'{level}'**
  String chessLevelNumber(int level);

  /// Screen-reader label of the chip in the chess settings that shows the bot's level of new games and opens the level card.
  ///
  /// In en, this message translates to:
  /// **'Level {level}. Choose another'**
  String chessLevelButton(int level);

  /// Screen-reader label of the small minus chip left of the level slider on the chess level card.
  ///
  /// In en, this message translates to:
  /// **'Lower level'**
  String get chessLevelLower;

  /// Screen-reader label of the small plus chip right of the level slider on the chess level card.
  ///
  /// In en, this message translates to:
  /// **'Higher level'**
  String get chessLevelHigher;

  /// The chess level card's action chip (shown in capitals): new games get this level.
  ///
  /// In en, this message translates to:
  /// **'Apply'**
  String get chessLevelApply;

  /// Label of the chess settings row that picks who the player plays against: the bot or a second player (shown in capitals).
  ///
  /// In en, this message translates to:
  /// **'Opponent'**
  String get chessSettingOpponent;

  /// Screen-reader label of the Bot choice of the chess Opponent setting.
  ///
  /// In en, this message translates to:
  /// **'Opponent: bot'**
  String get chessOpponentBotLabel;

  /// Screen-reader label of the 2 players choice of the chess Opponent setting.
  ///
  /// In en, this message translates to:
  /// **'Opponent: 2 players'**
  String get chessOpponentTwoLabel;

  /// Label of the chess settings row that shows the bot's level of new games, and the caption of the card that picks it (shown in capitals).
  ///
  /// In en, this message translates to:
  /// **'Level'**
  String get chessSettingLevel;

  /// Label of the chess settings row that picks which side the player plays against the bot (shown in capitals).
  ///
  /// In en, this message translates to:
  /// **'Your side'**
  String get chessSettingSide;

  /// A choice of the chess Your side setting: each new game draws the player's side.
  ///
  /// In en, this message translates to:
  /// **'Random'**
  String get chessSideRandom;

  /// Screen-reader label of the White choice of the chess Your side setting.
  ///
  /// In en, this message translates to:
  /// **'Your side: white'**
  String get chessSideWhiteLabel;

  /// Screen-reader label of the Black choice of the chess Your side setting.
  ///
  /// In en, this message translates to:
  /// **'Your side: black'**
  String get chessSideBlackLabel;

  /// Screen-reader label of the Random choice of the chess Your side setting.
  ///
  /// In en, this message translates to:
  /// **'Your side: random'**
  String get chessSideRandomLabel;

  /// Beside the pieces a chess side has captured: how many points of material it is ahead (pawn 1, knight and bishop 3, rook 5, queen 9).
  ///
  /// In en, this message translates to:
  /// **'+{points}'**
  String chessAhead(int points);

  /// Screen-reader label of one side's row beside the chess board: its name (chessBot, chessYou, chessWhite or chessBlack), what it has captured (chessCaptured… words joined, or chessCapturedNothing) and how many points of material it is ahead, if any.
  ///
  /// In en, this message translates to:
  /// **'{side}: captured {pieces}{ahead, plural, =0{} =1{, 1 point ahead} other{, {ahead} points ahead}}'**
  String chessSideLabel(String side, String pieces, int ahead);

  /// In chessSideLabel: the side has captured no piece.
  ///
  /// In en, this message translates to:
  /// **'nothing'**
  String get chessCapturedNothing;

  /// In chessSideLabel: the queens a side has captured.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{a queen} other{{count} queens}}'**
  String chessCapturedQueens(int count);

  /// In chessSideLabel: the rooks a side has captured.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{a rook} other{{count} rooks}}'**
  String chessCapturedRooks(int count);

  /// In chessSideLabel: the bishops a side has captured.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{a bishop} other{{count} bishops}}'**
  String chessCapturedBishops(int count);

  /// In chessSideLabel: the knights a side has captured.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{a knight} other{{count} knights}}'**
  String chessCapturedKnights(int count);

  /// In chessSideLabel: the pawns a side has captured.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{a pawn} other{{count} pawns}}'**
  String chessCapturedPawns(int count);

  /// Screen-reader label of the mark in the bot's row while it works out its move.
  ///
  /// In en, this message translates to:
  /// **'Bot is thinking'**
  String get chessThinking;

  /// Screen-reader label of the list of the game's moves beside or under the chess board.
  ///
  /// In en, this message translates to:
  /// **'Moves'**
  String get chessMoves;

  /// The number before a pair of moves (White's and Black's) in the move list, 1 for the first.
  ///
  /// In en, this message translates to:
  /// **'{number}'**
  String chessMoveNumber(int number);

  /// The capital letter chess notation uses for a piece, printed in the move list (chessMoveText). Use the letters players of the language write (German S, L, T, D, K). A pawn has none. Keep the keywords before the braces.
  ///
  /// In en, this message translates to:
  /// **'{piece, select, knight{N} bishop{B} rook{R} queen{Q} king{K} other{}}'**
  String chessPieceLetter(String piece);

  /// A move in chess notation, such as "Nf3", "Nbxd7+", "e8=Q": the piece's letter (chessPieceLetter, nothing for a pawn), the file or rank it came from where another could go there too, x for a capture, the square, the letter of the piece a pawn became (none for no promotion), + for check or # for checkmate.
  ///
  /// In en, this message translates to:
  /// **'{piece}{from}{takes, select, true{x} other{}}{square}{promotion, select, none{} other{={promotion}}}{mark, select, check{+} checkmate{#} other{}}'**
  String chessMoveText(
    String piece,
    String from,
    String takes,
    String square,
    String promotion,
    String mark,
  );

  /// Castling in chess notation, on the king's side (short) or the queen's side (long), with + for check or # for checkmate. The same in nearly every language; capital letters O.
  ///
  /// In en, this message translates to:
  /// **'{way, select, short{O-O} long{O-O-O} other{}}{mark, select, check{+} checkmate{#} other{}}'**
  String chessCastlingText(String way, String mark);

  /// Screen-reader label of one move in the move list, such as "3, white: knight b1 to c3" or "12, black: queen d8 takes h4, checkmate". Keep the keywords before the braces.
  ///
  /// In en, this message translates to:
  /// **'{number}, {side, select, white{white} black{black} other{}}: {piece, select, pawn{pawn} knight{knight} bishop{bishop} rook{rook} queen{queen} king{king} other{}} {from} {takes, select, true{takes} other{to}} {square}{promotion, select, knight{, becomes a knight} bishop{, becomes a bishop} rook{, becomes a rook} queen{, becomes a queen} other{}}{mark, select, check{, check} checkmate{, checkmate} other{}}'**
  String chessMoveLabel(
    int number,
    String side,
    String piece,
    String from,
    String takes,
    String square,
    String promotion,
    String mark,
  );

  /// Screen-reader label of a castling move in the move list, such as "5, white: castles king side". Keep the keywords before the braces.
  ///
  /// In en, this message translates to:
  /// **'{number}, {side, select, white{white} black{black} other{}}: castles {way, select, short{king side} long{queen side} other{}}{mark, select, check{, check} checkmate{, checkmate} other{}}'**
  String chessCastlingLabel(int number, String side, String way, String mark);

  /// How a chess game ended, the caption of the result card (shown in capitals): checkmate, stalemate (draw), the same position a third time (draw), fifty moves without a capture or pawn move (draw), or neither side has the pieces to mate (draw). Keep the keywords before the braces.
  ///
  /// In en, this message translates to:
  /// **'{end, select, checkmate{Checkmate} stalemate{Stalemate} repetition{Repetition} fiftyMoves{Fifty moves} notEnoughPieces{Not enough pieces} other{}}'**
  String chessEnd(String end);

  /// Headline of the chess result card: against the bot, whether the player won, lost or drew; between two players, which side won, or a draw. Keep the keywords before the braces.
  ///
  /// In en, this message translates to:
  /// **'{result, select, won{You won} lost{You lost} drawn{Draw} white{White wins} black{Black wins} other{}}'**
  String chessResult(String result);

  /// Label under the number of moves on the chess result card (shown in capitals); a move is White's and Black's together.
  ///
  /// In en, this message translates to:
  /// **'Moves'**
  String get chessWinMoves;

  /// Body of the Reset statistics question on the chess statistics panel: what the reset wipes.
  ///
  /// In en, this message translates to:
  /// **'Played, won and drawn games of every level go back to zero.'**
  String get chessResetMessage;

  /// Subtitle on the chess cover on the home screen, shown in spaced capitals: plain chess, against a bot of ten levels.
  ///
  /// In en, this message translates to:
  /// **'Classic · 10 levels'**
  String get chessCoverSubtitle;

  /// Tag at the top right of the chess cover on the home screen, shown in spaced capitals: how many people play (against the bot, or two on one phone).
  ///
  /// In en, this message translates to:
  /// **'1–2 players'**
  String get chessCoverPlayers;

  /// Shown instead of a game when its save is there but cannot be read (for example a disk error). The save is not changed.
  ///
  /// In en, this message translates to:
  /// **'This game could not be opened. Its save is kept.'**
  String get sessionLoadFailed;

  /// Shown on its own, instead of the home screen, when the app's storage folder cannot be opened at startup (for example a platform error). Nothing can be saved then.
  ///
  /// In en, this message translates to:
  /// **'The app could not open its storage. Please restart it.'**
  String get shellStartupFailed;

  /// The Home chip of every game screen (its screen-reader label upright, its label in capitals sideways), the chip below sessionLoadFailed and the win card's chip: goes back to the home screen. A game is saved, not abandoned.
  ///
  /// In en, this message translates to:
  /// **'Home'**
  String get sessionHome;

  /// Screen-reader label of the chip at the top right of a game screen: opens or closes the settings menu.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get sessionSettings;

  /// Row label in the settings menu, shown in capitals: whether the app plays its sounds. App-wide.
  ///
  /// In en, this message translates to:
  /// **'Sound'**
  String get sessionSettingSound;

  /// Choice on the settings menu's Sound switch, shown in capitals.
  ///
  /// In en, this message translates to:
  /// **'On'**
  String get sessionOn;

  /// Choice on the settings menu's Sound switch, shown in capitals.
  ///
  /// In en, this message translates to:
  /// **'Off'**
  String get sessionOff;

  /// Screen-reader label of the Sound switch's choice sessionOn.
  ///
  /// In en, this message translates to:
  /// **'Sound on'**
  String get sessionSoundOn;

  /// Screen-reader label of the Sound switch's choice sessionOff.
  ///
  /// In en, this message translates to:
  /// **'Sound off'**
  String get sessionSoundOff;

  /// Row label in the settings menu, shown in capitals: whether the app is in its day or night colours, or follows the system. App-wide.
  ///
  /// In en, this message translates to:
  /// **'Look'**
  String get sessionSettingLook;

  /// Choice on the settings menu's Look switch, shown in capitals: always the light colours.
  ///
  /// In en, this message translates to:
  /// **'Day'**
  String get sessionLookDay;

  /// Choice on the settings menu's Look switch, shown in capitals: always the night colours.
  ///
  /// In en, this message translates to:
  /// **'Night'**
  String get sessionLookNight;

  /// Screen-reader hint of the settings menu's Look row: with neither Day nor Night chosen, the app follows the system's light or dark mode.
  ///
  /// In en, this message translates to:
  /// **'Tap the chosen one again to follow the system'**
  String get sessionLookHint;

  /// Screen-reader label of the Look switch's choice sessionLookDay.
  ///
  /// In en, this message translates to:
  /// **'Look: day'**
  String get sessionLookDayLabel;

  /// Screen-reader label of the Look switch's choice sessionLookNight.
  ///
  /// In en, this message translates to:
  /// **'Look: night'**
  String get sessionLookNightLabel;

  /// Question on the card shown when the player changes a game's settings (board, draw count) while a game is being played.
  ///
  /// In en, this message translates to:
  /// **'Start a new game with these settings?'**
  String get sessionOptionsTitle;

  /// Message under sessionOptionsTitle: what starting now costs, and what happens if the player cancels.
  ///
  /// In en, this message translates to:
  /// **'This game isn\'t finished. It will count as lost. Or keep playing: the new settings start with your next game.'**
  String get sessionOptionsMessage;

  /// sessionOptionsMessage for a game the statistics don't count (chess between two players): the same message without the sentence that it will count as lost.
  ///
  /// In en, this message translates to:
  /// **'This game isn\'t finished. Or keep playing: the new settings start with your next game.'**
  String get sessionOptionsMessageUncounted;

  /// Title of the question asked before a started, unfinished game is left for a new one.
  ///
  /// In en, this message translates to:
  /// **'Start a new game?'**
  String get sessionAbandonTitle;

  /// Text of the question asked before a started, unfinished game is left for a new one.
  ///
  /// In en, this message translates to:
  /// **'This game isn\'t finished. It will count as lost.'**
  String get sessionAbandonMessage;

  /// sessionAbandonMessage for a game the statistics don't count (chess between two players): the same text without the sentence that it will count as lost.
  ///
  /// In en, this message translates to:
  /// **'This game isn\'t finished.'**
  String get sessionAbandonMessageUncounted;

  /// Chip on a confirmation card that answers no and closes it; also the screen-reader label of the area around the card.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get sessionCancel;

  /// Chip beside Close on the statistics panel, and the action chip of the card that asks to reset the statistics.
  ///
  /// In en, this message translates to:
  /// **'Reset'**
  String get sessionReset;

  /// Screen-reader label of the Reset chip on the statistics panel.
  ///
  /// In en, this message translates to:
  /// **'Reset statistics'**
  String get sessionResetStats;

  /// Question asked before a game's statistics are reset.
  ///
  /// In en, this message translates to:
  /// **'Reset statistics?'**
  String get sessionResetTitle;

  /// A play time, on the win card and as a best time in the statistics panel: whole minutes, then the seconds always as two digits, like 0:04 or 12:30.
  ///
  /// In en, this message translates to:
  /// **'{minutes}:{seconds}'**
  String sessionClock(int minutes, String seconds);

  /// Chip on the settings menu and title of the panel it opens (shown in capitals on the panel): the results of the games played so far.
  ///
  /// In en, this message translates to:
  /// **'Statistics'**
  String get sessionStatistics;

  /// Row label in the statistics panel, shown in capitals: how many games ended, won, drawn, lost or abandoned.
  ///
  /// In en, this message translates to:
  /// **'Played'**
  String get sessionStatsPlayed;

  /// Row label in the statistics panel, shown in capitals: how many games were won.
  ///
  /// In en, this message translates to:
  /// **'Won'**
  String get sessionStatsWon;

  /// Row label in the statistics panel, shown in capitals: how many games ended in a draw. Shown only for a game that can end in a draw (chess).
  ///
  /// In en, this message translates to:
  /// **'Drawn'**
  String get sessionStatsDrawn;

  /// Row label in the statistics panel, shown in capitals: the share of played games that were won.
  ///
  /// In en, this message translates to:
  /// **'Win rate'**
  String get sessionStatsWinRate;

  /// Row label in the statistics panel, shown in capitals: the fastest win.
  ///
  /// In en, this message translates to:
  /// **'Best time'**
  String get sessionStatsBestTime;

  /// A win rate in the statistics panel, in whole percent, like 33%.
  ///
  /// In en, this message translates to:
  /// **'{percent}%'**
  String sessionStatsPercent(int percent);

  /// Shown in the statistics panel in place of a win rate or best time that does not exist yet (nothing played, or no win).
  ///
  /// In en, this message translates to:
  /// **'–'**
  String get sessionStatsNone;

  /// Chip on the statistics panel (shown in capitals) and its screen-reader label: closes the panel.
  ///
  /// In en, this message translates to:
  /// **'Close'**
  String get sessionStatsClose;
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['en'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return AppLocalizationsEn();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
