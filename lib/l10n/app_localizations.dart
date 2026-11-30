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

  /// The app's name, shown in the home screen's title bar and as the task title.
  ///
  /// In en, this message translates to:
  /// **'Plain & Simple Games'**
  String get shellAppTitle;

  /// Shown on the home screen while no game is available yet.
  ///
  /// In en, this message translates to:
  /// **'The first game is on its way.'**
  String get shellNoGames;

  /// One-line promise shown at the bottom of the home screen.
  ///
  /// In en, this message translates to:
  /// **'No ads. No tracking. No network. Your progress stays on this device.'**
  String get shellPromise;

  /// Small label under a game's name on the home screen, shown only in debug builds for games that are not finished.
  ///
  /// In en, this message translates to:
  /// **'In development'**
  String get shellInDevelopment;

  /// The name of the game Klondike, as players know it: shown on the home screen and in the game's title bar.
  ///
  /// In en, this message translates to:
  /// **'Solitaire'**
  String get klondikeTitle;

  /// Toolbar button, the confirmation's button and the win message's button: deals a new game.
  ///
  /// In en, this message translates to:
  /// **'New game'**
  String get klondikeNewGame;

  /// Toolbar button: takes back the last move, together with the moves to the foundations it set off.
  ///
  /// In en, this message translates to:
  /// **'Undo'**
  String get klondikeUndo;

  /// Toolbar button: plays the last undone move again.
  ///
  /// In en, this message translates to:
  /// **'Redo'**
  String get klondikeRedo;

  /// Toolbar button: goes back to the start of the same deal.
  ///
  /// In en, this message translates to:
  /// **'Restart'**
  String get klondikeRestart;

  /// Status line: how many moves were played in this game, the automatic ones included.
  ///
  /// In en, this message translates to:
  /// **'Moves: {count}'**
  String klondikeMoves(int count);

  /// Title of the question asked before a started, unfinished game is left for a new one.
  ///
  /// In en, this message translates to:
  /// **'Start a new game?'**
  String get klondikeAbandonTitle;

  /// Text of the question asked before a started, unfinished game is left for a new one.
  ///
  /// In en, this message translates to:
  /// **'This game isn\'t finished. It will count as lost.'**
  String get klondikeAbandonMessage;

  /// Shown when every card is on the foundations.
  ///
  /// In en, this message translates to:
  /// **'You won!'**
  String get klondikeWon;

  /// Screen-reader label of the stock, the face-down pile that is tapped to turn up cards.
  ///
  /// In en, this message translates to:
  /// **'stock'**
  String get klondikeStock;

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
