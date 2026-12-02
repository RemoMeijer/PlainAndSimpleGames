import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:plainsimplegames_core/engine/rules.dart';
import 'package:plainsimplegames_core/games/klondike/deal.dart';
import 'package:plainsimplegames_core/games/klondike/move.dart';
import 'package:plainsimplegames_core/games/klondike/options.dart';
import 'package:plainsimplegames_core/games/klondike/rules.dart';
import 'package:plainsimplegames_core/games/klondike/state.dart';

import 'games/klondike/cover.dart';
import 'games/klondike/screen.dart';
import 'l10n/app_localizations.dart';
import 'platform/sound.dart';
import 'platform/storage.dart';
import 'retro/background.dart';
import 'retro/chip_button.dart';
import 'retro/colors.dart';
import 'retro/cover.dart';
import 'retro/system_bars.dart';
import 'retro/type.dart';
import 'session/session_controller.dart';
import 'session/session_host.dart';
import 'session/settings.dart';
import 'session/sound_effects.dart';
import 'session/stats.dart';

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
    cover: klondikeCover,
  ),
];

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
  });

  final Rules<O, D, S, M> _rules;

  final Widget Function(
    SessionController<O, D, S, M> controller,
    SettingsController settings,
    SoundEffects sound,
  )
  _screen;

  final String Function(AppLocalizations l10n) _title;

  final CoverArt Function(BuildContext context) _cover;

  /// The game's id ([Rules.id]), stable forever: saves and stats are keyed by it.
  String get id => _rules.id;

  /// The game's title in the app's language, read from the generated localizations (which
  /// cannot look a title up by id). Its type has no type arguments, so it is safe through the
  /// erased list type.
  String title(AppLocalizations l10n) => _title(l10n);

  /// What the game brings to its cover on the home screen, in the context's colours and
  /// language. Its type has no type arguments either.
  CoverArt cover(BuildContext context) => _cover(context);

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
    failed: (_) => _LoadFailed(sound),
  );
}

/// The page a game shows when it cannot be loaded (see [SessionHost.failed]): the empty table,
/// a short message and the Home chip. It lives here because the session layer may not use the
/// look's widgets or the app's words, and every game shows the same page.
class _LoadFailed extends StatelessWidget {
  const _LoadFailed(this.sound);

  final SoundEffects sound;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = RetroColors.of(context);
    return RetroPressSound(
      onPress: () => sound.play(SoundEffect.press),
      child: RetroSystemBars(
        child: CustomPaint(
          painter: BackgroundPainter.table(colors),
          child: SafeArea(
            child: Center(
              child: Padding(
                padding: const EdgeInsets.all(32),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      l10n.sessionLoadFailed,
                      textAlign: TextAlign.center,
                      style: RetroType.screenTitle.copyWith(color: colors.hud),
                    ),
                    const SizedBox(height: 24),
                    RetroChipButton(
                      semanticLabel: l10n.sessionHome,
                      label: l10n.sessionHome,
                      icon: const Icon(Icons.home_outlined),
                      onPressed: () => unawaited(Navigator.maybePop(context)),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
