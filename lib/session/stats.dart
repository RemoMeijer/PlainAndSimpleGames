import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:plainsimplegames_core/engine/stats.dart';

import '../platform/storage.dart';

/// The app's one [Stats], loaded at start and saved in `stats.json` (ARCHITECTURE.md §7) every
/// time a game is recorded. What counts and when is the `SessionController`'s part (§6).
final class StatsController {
  StatsController._(this._storage, this._stats);

  /// Reads `stats.json` from [storage]; a missing or broken file gives empty stats, and a
  /// broken entry is dropped on its own (see [Stats.fromJson]).
  static Future<StatsController> load(AppStorage storage) async =>
      StatsController._(
        storage,
        Stats.fromJson(await storage.readJson(_fileName)),
      );

  static const _fileName = 'stats.json';

  final AppStorage _storage;

  Stats _stats;

  Stats get stats => _stats;

  /// Records one ended game (see [Stats.record]) and saves the stats.
  void record(String game, String key, {required bool won, int? timeMs}) {
    _stats = _stats.record(game, key, won: won, timeMs: timeMs);
    unawaited(_save(_stats));
  }

  /// Like the settings' save, a failure cannot reach the game that ended, so it goes to
  /// Flutter's error reporting. The next recorded game writes the whole file again.
  Future<void> _save(Stats value) async {
    try {
      await _storage.writeJson(_fileName, value.toJson());
    } on Exception catch (exception, stack) {
      FlutterError.reportError(
        FlutterErrorDetails(
          exception: exception,
          stack: stack,
          library: 'session',
          context: ErrorDescription('while saving the stats'),
        ),
      );
    }
  }
}
