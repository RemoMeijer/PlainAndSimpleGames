import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:plainsimplegames_core/engine/rules.dart';

import '../platform/storage.dart';
import 'read_or_report.dart';

/// The player's settings (docs/ARCHITECTURE.md §7), as stored in `settings.json`.
///
/// Only what a sheet asks for, in three kinds (docs/ARCHITECTURE.md §7): app-wide preferences
/// (sound, docs/look.md §8.6 and §11; the look, day or night or follow the system, §12), each
/// game's default options (its rules, from the next deal) and each game's screen preferences
/// (how its screen lies, at once). There is no animations switch (reduced motion follows the
/// system, docs/ARCHITECTURE.md §9) and no auto-move (game sheet C5).
@immutable
final class Settings {
  const Settings({
    this.sound = true,
    this.look = LookSetting.auto,
    this.options = const {},
    this.prefs = const {},
  });

  /// Reads what [toJson] wrote. Never throws: a broken file counts as no file (§7), unknown keys
  /// are ignored, and a key with a value of the wrong type keeps its default.
  factory Settings.fromJson(Object? json) {
    if (json is! Map<String, Object?>) return const Settings();
    return Settings(
      sound: switch (json['sound']) {
        final bool sound => sound,
        _ => true,
      },
      look: LookSetting.values.asNameMap()[json['look']] ?? LookSetting.auto,
      options: switch (json['options']) {
        final Map<String, Object?> options => Map.unmodifiable(options),
        _ => const {},
      },
      prefs: switch (json['prefs']) {
        final Map<String, Object?> prefs => Map.unmodifiable(prefs),
        _ => const {},
      },
    );
  }

  /// Whether the app plays sounds; app-wide, on by default (look.md §11).
  final bool sound;

  /// Which look the whole app wears; [LookSetting.auto] follows the system (look.md §12).
  final LookSetting look;

  /// Per game id, the options a new game of it starts with, as that game's
  /// [Rules.encodeOptions] wrote them. Kept encoded so this class knows no game; a value its
  /// game no longer accepts is ignored when read (see [SettingsController.optionsFor]).
  final Map<String, Object?> options;

  /// Per game id, its screen preferences, as that game's [PrefsCodec] wrote them: how its
  /// screen lies, never what its rules do, so they apply at once and split no stats. Kept
  /// encoded like [options]; a value its game no longer reads gives its defaults (see
  /// [SettingsController.prefsFor]).
  final Map<String, Object?> prefs;

  Settings copyWith({bool? sound, LookSetting? look}) => Settings(
    sound: sound ?? this.sound,
    look: look ?? this.look,
    options: options,
    prefs: prefs,
  );

  /// These settings with [encoded] as the default options of game [gameId].
  Settings withOptions(String gameId, Object? encoded) => Settings(
    sound: sound,
    look: look,
    options: Map.unmodifiable({...options, gameId: encoded}),
    prefs: prefs,
  );

  /// These settings with [encoded] as the screen preferences of game [gameId].
  Settings withPrefs(String gameId, Object? encoded) => Settings(
    sound: sound,
    look: look,
    options: options,
    prefs: Map.unmodifiable({...prefs, gameId: encoded}),
  );

  /// The default look and empty prefs are left out, so a file that never had those keys reads
  /// and writes back the same (golden `settings_v1.json`).
  Map<String, Object?> toJson() => {
    'sound': sound,
    if (look != LookSetting.auto) 'look': look.name,
    'options': options,
    if (prefs.isNotEmpty) 'prefs': prefs,
  };
}

/// How one game reads and writes its screen preferences [P] in `settings.json` (see
/// [Settings.prefs]). The game's own UI code implements it, so this layer knows no game.
abstract interface class PrefsCodec<P> {
  /// The game's id ([Rules.id]): the preferences are stored under it.
  String get gameId;

  /// The preferences before the player changes anything.
  P get defaults;

  /// Reads what [encode] wrote. Never throws: a value it cannot read, or a key in it, gives
  /// the default, because the file may be damaged or come from another version.
  P decode(Object? json);

  /// Turns [prefs] into a plain JSON value. Keep its keys and values stable, so the player's
  /// choice survives an update.
  Object? encode(P prefs);
}

/// Which colours the app wears: the system's, or one of the two editions (look.md §12).
enum LookSetting { auto, day, night }

/// The app's one [Settings], loaded at start and saved in `settings.json` on every change.
final class SettingsController extends ChangeNotifier {
  SettingsController._(this._storage, this._settings, this._writable);

  /// Reads `settings.json` from [storage]; a missing or broken file gives the defaults. Never
  /// throws: a file that cannot be read gives the defaults too, and is then never written over
  /// (see [readOrReport]).
  static Future<SettingsController> load(AppStorage storage) async {
    final read = await readOrReport(storage, _fileName);
    return SettingsController._(
      storage,
      Settings.fromJson(read.json),
      read.writable,
    );
  }

  static const _fileName = 'settings.json';

  final AppStorage _storage;

  Settings _settings;

  /// False when `settings.json` was there but could not be read: changes then last until the
  /// app is closed.
  final bool _writable;

  Settings get settings => _settings;

  /// Changes apply at once and are saved, unless the file could not be read; there is no OK
  /// button (look.md §8.6).
  set settings(Settings value) {
    _settings = value;
    if (_writable) unawaited(_save(value));
    notifyListeners();
  }

  /// The options a new game of [rules] starts with: the stored ones, or the game's defaults
  /// when none are stored or its rules no longer accept them.
  O optionsFor<O, D, S, M>(Rules<O, D, S, M> rules) {
    final stored = _settings.options[rules.id];
    if (stored == null) return rules.defaultOptions;
    try {
      return rules.decodeOptions(stored);
    } on FormatException {
      return rules.defaultOptions;
    }
  }

  /// Makes [options] the default of [rules]' game. A running game keeps its own options: they
  /// were copied into its state when it was dealt (§4), so this counts from the next deal.
  void setOptions<O, D, S, M>(Rules<O, D, S, M> rules, O options) =>
      settings = _settings.withOptions(rules.id, rules.encodeOptions(options));

  /// The screen preferences of [codec]'s game: the stored ones, or its defaults when none are
  /// stored or they no longer decode.
  P prefsFor<P>(PrefsCodec<P> codec) => switch (_settings.prefs[codec.gameId]) {
    null => codec.defaults,
    final stored => codec.decode(stored),
  };

  /// Makes [prefs] the screen preferences of [codec]'s game. Unlike options they apply at once,
  /// to the game on screen too.
  void setPrefs<P>(PrefsCodec<P> codec, P prefs) =>
      settings = _settings.withPrefs(codec.gameId, codec.encode(prefs));

  /// Like a game's save (see `SessionController`), a failure cannot reach the screen that
  /// changed the setting, so it goes to Flutter's error reporting. The next change writes the
  /// whole file again.
  Future<void> _save(Settings value) async {
    try {
      await _storage.writeJson(_fileName, value.toJson());
    } on Exception catch (exception, stack) {
      FlutterError.reportError(
        FlutterErrorDetails(
          exception: exception,
          stack: stack,
          library: 'session',
          context: ErrorDescription('while saving the settings'),
        ),
      );
    }
  }
}
