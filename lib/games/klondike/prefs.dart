import 'package:flutter/foundation.dart';
import 'package:plainsimplegames_core/games/klondike/rules.dart';

import '../../session/settings.dart';
import 'layout.dart';

export 'layout.dart' show DeckSide;

/// Solitaire's screen preferences (docs/ARCHITECTURE.md §7): how its screen lies, never what
/// its rules do, so they apply at once, stay out of `KlondikeOptions`, saves and stats keys.
@immutable
final class KlondikePrefs {
  const KlondikePrefs({this.deck = DeckSide.right});

  /// Right by default, where the sideways side column always stood.
  final DeckSide deck;
}

/// Reads and writes [KlondikePrefs] in `settings.json` as `{"deck": "right"}`.
const klondikePrefs = KlondikePrefsCodec();

final class KlondikePrefsCodec implements PrefsCodec<KlondikePrefs> {
  const KlondikePrefsCodec();

  @override
  String get gameId => const KlondikeRules().id;

  @override
  KlondikePrefs get defaults => const KlondikePrefs();

  @override
  KlondikePrefs decode(Object? json) => KlondikePrefs(
    deck: switch (json) {
      {'deck': final String deck} =>
        DeckSide.values.asNameMap()[deck] ?? defaults.deck,
      _ => defaults.deck,
    },
  );

  @override
  Object? encode(KlondikePrefs prefs) => {'deck': prefs.deck.name};
}
