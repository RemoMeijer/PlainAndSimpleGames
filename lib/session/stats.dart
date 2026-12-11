import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:plainsimplegames_core/engine/rules.dart';
import 'package:plainsimplegames_core/engine/stats.dart';

import '../platform/storage.dart';
import 'read_or_report.dart';

/// The app's one [Stats], loaded at start and saved in `stats.json` (docs/ARCHITECTURE.md §7) every
/// time a game is recorded or the player clears a game's results. What counts and when is the
/// `SessionController`'s part (§6).
final class StatsController {
  StatsController._(this._storage, this._stats, this._writable);

  /// Reads `stats.json` from [storage]; a missing or broken file gives empty stats, and a
  /// broken entry is dropped on its own (see [Stats.fromJson]). Never throws: a file that
  /// cannot be read gives empty stats too, and is then never written over (see
  /// [readOrReport]).
  static Future<StatsController> load(AppStorage storage) async {
    final read = await readOrReport(storage, _fileName);
    return StatsController._(storage, Stats.fromJson(read.json), read.writable);
  }

  static const _fileName = 'stats.json';

  final AppStorage _storage;

  Stats _stats;

  /// False when `stats.json` was there but could not be read: the stats of this run then stay
  /// in memory.
  final bool _writable;

  Stats get stats => _stats;

  /// Records one ended game (see [Stats.record]) and saves the stats, unless the file could not
  /// be read.
  void record(String game, String key, {required Outcome result, int? timeMs}) {
    _stats = _stats.record(game, key, result: result, timeMs: timeMs);
    if (_writable) unawaited(_save(_stats));
  }

  /// Forgets everything recorded for [game] (see [Stats.clear]) and saves the stats, unless the
  /// file could not be read.
  void clear(String game) {
    _stats = _stats.clear(game);
    if (_writable) unawaited(_save(_stats));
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
