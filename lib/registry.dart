import 'package:flutter/widgets.dart';
import 'package:plainsimplegames_core/engine/rules.dart';
import 'package:plainsimplegames_core/games/klondike/deal.dart';
import 'package:plainsimplegames_core/games/klondike/move.dart';
import 'package:plainsimplegames_core/games/klondike/options.dart';
import 'package:plainsimplegames_core/games/klondike/rules.dart';
import 'package:plainsimplegames_core/games/klondike/state.dart';

import 'games/klondike/screen.dart';
import 'l10n/app_localizations.dart';
import 'platform/storage.dart';
import 'session/session_controller.dart';
import 'session/session_host.dart';

/// The games the app ships (ARCHITECTURE.md §8): one line per game, with explicit type
/// arguments.
final games = <GameEntry<Object?, Object?, Object?, Object?>>[];

/// Games still being built, shown only in debug builds. A game's line moves to [games] when the
/// game is done.
final debugGames = <GameEntry<Object?, Object?, Object?, Object?>>[
  GameEntry<KlondikeOptions, KlondikeDeal, KlondikeState, KlondikeMove>(
    const KlondikeRules(),
    KlondikeScreen.new,
    title: (l10n) => l10n.klondikeTitle,
  ),
];

/// One game of the registry: its rules and its screen.
///
/// The lists hold entries of different games, so their element type can only be
/// `GameEntry<Object?, Object?, Object?, Object?>`. Reading a field whose type takes a type
/// argument as a parameter, like the screen function, through that type throws a `TypeError` at
/// runtime. So the typed fields are private, and the public members have no type arguments in
/// their types: they run inside the entry, where the real types are known.
final class GameEntry<O, D, S, M> {
  // Not const: the analyzer of the pinned SDK wrongly reports that a constant whose type
  // arguments include an extension type throws, and every game's move type is one (§4).
  GameEntry(this._rules, this._screen, {required this._title});

  final Rules<O, D, S, M> _rules;

  final Widget Function(SessionController<O, D, S, M> controller) _screen;

  final String Function(AppLocalizations l10n) _title;

  /// The game's id ([Rules.id]), stable forever: saves and stats are keyed by it.
  String get id => _rules.id;

  /// The game's title in the app's language, read from the generated localizations (which
  /// cannot look a title up by id). Its type has no type arguments, so it is safe through the
  /// erased list type.
  String title(AppLocalizations l10n) => _title(l10n);

  /// The game's screen, on the game saved in [storage] or a new one, owned by the returned
  /// widget (see [SessionHost]).
  Widget open(AppStorage storage) =>
      SessionHost<O, D, S, M>(rules: _rules, storage: storage, screen: _screen);
}
