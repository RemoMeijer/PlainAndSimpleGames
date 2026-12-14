import 'package:material_ui/material_ui.dart';
import 'package:plainsimplegames_core/engine/rules.dart';
import 'package:plainsimplegames_core/games/chess/deal.dart';
import 'package:plainsimplegames_core/games/chess/move.dart';
import 'package:plainsimplegames_core/games/chess/options.dart';
import 'package:plainsimplegames_core/games/chess/rules.dart';
import 'package:plainsimplegames_core/games/chess/state.dart';
import 'package:plainsimplegames_core/games/klondike/deal.dart';
import 'package:plainsimplegames_core/games/klondike/move.dart';
import 'package:plainsimplegames_core/games/klondike/options.dart';
import 'package:plainsimplegames_core/games/klondike/rules.dart';
import 'package:plainsimplegames_core/games/klondike/state.dart';
import 'package:plainsimplegames_core/games/mines/deal.dart';
import 'package:plainsimplegames_core/games/mines/move.dart';
import 'package:plainsimplegames_core/games/mines/options.dart';
import 'package:plainsimplegames_core/games/mines/rules.dart';
import 'package:plainsimplegames_core/games/mines/state.dart';
import 'package:plainsimplegames_core/games/sudoku/deal.dart';
import 'package:plainsimplegames_core/games/sudoku/move.dart';
import 'package:plainsimplegames_core/games/sudoku/options.dart';
import 'package:plainsimplegames_core/games/sudoku/rules.dart';
import 'package:plainsimplegames_core/games/sudoku/state.dart';

import 'games/chess/computer.dart';
import 'games/chess/cover.dart';
import 'games/chess/screen.dart';
import 'games/klondike/cover.dart';
import 'games/klondike/deals.dart';
import 'games/klondike/screen.dart';
import 'games/mines/cover.dart';
import 'games/mines/screen.dart';
import 'games/sudoku/cover.dart';
import 'games/sudoku/deals.dart';
import 'games/sudoku/screen.dart';
import 'l10n/app_localizations.dart';
import 'platform/storage.dart';
import 'retro/cover_art.dart';
import 'session/opponent.dart';
import 'session/session_controller.dart';
import 'session/session_host.dart';
import 'session/settings.dart';
import 'session/sound_effects.dart';
import 'session/stats.dart';

/// The games the app ships (docs/ARCHITECTURE.md §8): one line per game, with explicit type
/// arguments.
final games = <GameEntry<Object?, Object?, Object?, Object?>>[
  GameEntry<KlondikeOptions, KlondikeDeal, KlondikeState, KlondikeMove>(
    const KlondikeRules(),
    KlondikeScreen.new,
    title: (l10n) => l10n.klondikeTitle,
    cover: klondikeCover,
    newSeed: klondikeNewSeed,
  ),
  GameEntry<MinesOptions, MinesDeal, MinesState, MinesMove>(
    const MinesRules(),
    MinesScreen.new,
    title: (l10n) => l10n.minesTitle,
    cover: minesCover,
    withoutCheck: (o) => MinesOptions(
      width: o.width,
      height: o.height,
      mines: o.mines,
      noGuess: false,
    ),
  ),
  GameEntry<SudokuOptions, SudokuDeal, SudokuState, SudokuMove>(
    const SudokuRules(),
    SudokuScreen.new,
    title: (l10n) => l10n.sudokuTitle,
    cover: (context, options) => sudokuCover(context),
    newSeed: sudokuNewSeed,
  ),
];

/// Games still being built, shown only in debug builds. A game's line moves to [games] when the
/// game is done.
final debugGames = <GameEntry<Object?, Object?, Object?, Object?>>[
  GameEntry<ChessOptions, ChessDeal, ChessState, ChessMove>(
    const ChessRules(),
    ChessScreen.new,
    title: (l10n) => l10n.chessTitle,
    cover: (context, options) => chessCover(context),
    opponent: chessOpponent,
  ),
];

/// Games that are not out yet, shown after the real ones in every build as covers that open
/// nothing (docs/look.md §7.4). A line goes when its game moves to [games]. While the game is
/// in [debugGames] the line stays, so release builds keep its cover; a build that shows the
/// game itself leaves its cover out (see [ComingSoonEntry.id]).
final comingSoon = <ComingSoonEntry>[];

/// A game that is not out yet: a title and a cover, with no rules and no screen.
final class ComingSoonEntry {
  const ComingSoonEntry({required this.title, required this.cover, this.id});

  /// The game's id once it exists as a debug game: a build that shows that game leaves this
  /// cover out, so it isn't there twice. Null for a game with no code yet.
  final String? id;

  /// The game's title in the app's language.
  final String Function(AppLocalizations l10n) title;

  /// The cover, in the context's colours and language.
  final CoverArt Function(BuildContext context) cover;
}

/// One game of the registry: its rules, its screen and its cover on the home screen.
///
/// The lists hold entries of different games, so their element type can only be
/// `GameEntry<Object?, Object?, Object?, Object?>`. Reading a field whose type takes a type
/// argument as a parameter, like the screen function, through that type throws a `TypeError` at
/// runtime. So the typed fields are private, and the public members have no type arguments in
/// their types: they run inside the entry, where the real types are known.
final class GameEntry<O, D, S, M> {
  // Not const: the analyzer of the pinned SDK wrongly reports that a constant whose type
  // arguments include an extension type throws, and every game's move type is one (§4).
  GameEntry(
    this._rules,
    this._screen, {
    required this._title,
    required this._cover,
    this._newSeed = randomSeed,
    this._withoutCheck,
    this._opponent,
  });

  final Rules<O, D, S, M> _rules;

  final Widget Function(
    SessionController<O, D, S, M> controller,
    SettingsController settings,
    SoundEffects sound,
  )
  _screen;

  final String Function(AppLocalizations l10n) _title;

  final CoverArt Function(BuildContext context, O options) _cover;

  /// Picks each new game's deal number from its options and the previous deal's (see
  /// [SessionController.load]); by default any random one.
  final int Function(O options, int? previous) _newSeed;

  /// The options of a quick deal for "Play without check" (see [SessionController]); null for
  /// a game that deals at once.
  final O Function(O options)? _withoutCheck;

  /// The computer the player plays against (see [SessionController]); null for a game without
  /// one.
  final Opponent<O, D, S, M>? _opponent;

  /// The game's id ([Rules.id]), stable forever: saves and stats are keyed by it.
  String get id => _rules.id;

  /// The game's title in the app's language, read from the generated localizations (which
  /// cannot look a title up by id). Its type has no type arguments, so it is safe through the
  /// erased list type.
  String title(AppLocalizations l10n) => _title(l10n);

  /// What the game brings to its cover on the home screen, in the context's colours and
  /// language, for the default options in [settings] (a cover may name them). Its type has no
  /// type arguments either.
  CoverArt cover(BuildContext context, SettingsController settings) =>
      _cover(context, settings.optionsFor(_rules));

  /// The game's screen, on the game saved in [storage] or a new one with the default options in
  /// [settings], owned by the returned widget (see [SessionHost]). Its results go to [stats];
  /// it plays its sounds through [sound].
  Widget open(
    AppStorage storage,
    SettingsController settings,
    StatsController stats,
    SoundEffects sound,
  ) => SessionHost<O, D, S, M>(
    rules: _rules,
    storage: storage,
    settings: settings,
    stats: stats,
    sound: sound,
    screen: _screen,
    newSeed: _newSeed,
    withoutCheck: _withoutCheck,
    opponent: _opponent,
  );
}
