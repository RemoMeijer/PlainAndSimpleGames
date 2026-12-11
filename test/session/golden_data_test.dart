import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:plainsimplegames/games/klondike/prefs.dart';
import 'package:plainsimplegames/platform/storage.dart';
import 'package:plainsimplegames/session/session_controller.dart';
import 'package:plainsimplegames/session/settings.dart';
import 'package:plainsimplegames/session/stats.dart';
import 'package:plainsimplegames_core/engine/rules.dart';
import 'package:plainsimplegames_core/games/klondike/options.dart';
import 'package:plainsimplegames_core/games/klondike/rules.dart';
import 'package:plainsimplegames_core/games/mines/rules.dart';

/// Player data written by an earlier version must keep reading the same, or an update would
/// silently reset it (docs/ARCHITECTURE.md §9). The files in `test/golden/` are never edited.
const _frozen =
    'a frozen file no longer reads as it did: a key was renamed or its meaning '
    'changed. Never edit a golden; keep reading the old format (docs/ARCHITECTURE.md §9)';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory dir;

  setUp(() => dir = Directory.systemTemp.createTempSync('golden_data_test'));
  tearDown(() => dir.deleteSync(recursive: true));

  /// Puts the file at path [name] where the app keeps [target] and returns the storage over it.
  AppStorage storageWith(String name, String target) {
    final out = File('${dir.path}/$target')..createSync(recursive: true);
    File(name).copySync(out.path);
    return AppStorage(dir);
  }

  test('settings_v1.json reads as the settings it was written for', () async {
    final storage = storageWith(
      'test/golden/settings_v1.json',
      'settings.json',
    );
    final controller = await SettingsController.load(storage);
    expect(controller.settings.sound, isFalse, reason: _frozen);
    expect(controller.settings.options, {
      'klondike': {'draw': 3},
    }, reason: _frozen);
    expect(
      controller.optionsFor(const KlondikeRules()).draw,
      DrawCount.three,
      reason: _frozen,
    );
    expect(
      controller.settings.toJson(),
      jsonDecode(File('test/golden/settings_v1.json').readAsStringSync()),
      reason: _frozen,
    );
  });

  test('settings_v2.json adds the Look; v1 reads as Auto', () async {
    final storage = storageWith(
      'test/golden/settings_v2.json',
      'settings.json',
    );
    final controller = await SettingsController.load(storage);
    expect(controller.settings.look, LookSetting.night, reason: _frozen);
    expect(controller.settings.sound, isTrue, reason: _frozen);
    expect(
      controller.settings.toJson(),
      jsonDecode(File('test/golden/settings_v2.json').readAsStringSync()),
      reason: _frozen,
    );
    expect(
      Settings.fromJson(
        jsonDecode(File('test/golden/settings_v1.json').readAsStringSync()),
      ).look,
      LookSetting.auto,
      reason: _frozen,
    );
  });

  test(
    'settings_v3.json adds per-game screen prefs; v2 reads as none',
    () async {
      final storage = storageWith(
        'test/golden/settings_v3.json',
        'settings.json',
      );
      final controller = await SettingsController.load(storage);
      expect(controller.settings.prefs, {
        'klondike': {'deck': 'left'},
      }, reason: _frozen);
      expect(
        controller.prefsFor(klondikePrefs).deck,
        DeckSide.left,
        reason: _frozen,
      );
      expect(
        controller.settings.toJson(),
        jsonDecode(File('test/golden/settings_v3.json').readAsStringSync()),
        reason: _frozen,
      );
      expect(
        Settings.fromJson(
          jsonDecode(File('test/golden/settings_v2.json').readAsStringSync()),
        ).prefs,
        isEmpty,
        reason: _frozen,
      );
    },
  );

  test(
    'settings_v4.json holds Minesweeper options; v3 reads as the default',
    () async {
      final storage = storageWith(
        'test/golden/settings_v4.json',
        'settings.json',
      );
      final controller = await SettingsController.load(storage);
      final options = controller.optionsFor(const MinesRules());
      expect((options.width, options.height, options.mines), (16, 16, 40));
      expect(options.noGuess, isFalse, reason: _frozen);
      expect(const MinesRules().statsKey(options), 'medium', reason: _frozen);
      expect(
        controller.settings.toJson(),
        jsonDecode(File('test/golden/settings_v4.json').readAsStringSync()),
        reason: _frozen,
      );
      final v3 = await SettingsController.load(
        storageWith('test/golden/settings_v3.json', 'settings.json'),
      );
      expect(
        const MinesRules().encodeOptions(v3.optionsFor(const MinesRules())),
        const MinesRules().encodeOptions(const MinesRules().defaultOptions),
      );
    },
  );

  test('stats_v1.json reads as the counters it was written for', () async {
    final storage = storageWith('test/golden/stats_v1.json', 'stats.json');
    final stats = (await StatsController.load(storage)).stats;
    expect(stats.of('klondike', 'draw1'), (
      played: 12,
      won: 5,
      drawn: 0,
      bestMs: 84210,
    ), reason: _frozen);
    expect(stats.of('klondike', 'draw3'), (
      played: 4,
      won: 0,
      drawn: 0,
      bestMs: null,
    ), reason: _frozen);
    expect(
      stats.toJson(),
      jsonDecode(File('test/golden/stats_v1.json').readAsStringSync()),
      reason: _frozen,
    );
  });

  test('stats_v2.json holds the five Minesweeper keys', () async {
    final storage = storageWith('test/golden/stats_v2.json', 'stats.json');
    final stats = (await StatsController.load(storage)).stats;
    expect(stats.of('mines', 'easy'), (
      played: 3,
      won: 2,
      drawn: 0,
      bestMs: 41000,
    ), reason: _frozen);
    expect(stats.of('mines', 'custom').won, 4, reason: _frozen);
    expect(stats.of('mines', 'expert').bestMs, 300500, reason: _frozen);
    expect(
      stats.toJson(),
      jsonDecode(File('test/golden/stats_v2.json').readAsStringSync()),
      reason: _frozen,
    );
  });

  test(
    'a golden won Klondike save is dropped on load, stats untouched',
    () async {
      final storage = storageWith(
        'core/test/golden/klondike/won_save.json',
        'saves/klondike.json',
      );
      final stats = await StatsController.load(storage);
      final game = await SessionController.load(
        const KlondikeRules(),
        storage,
        nowMs: () => 0,
        newSeed: (_, _) => 6,
        stats: stats,
      );
      addTearDown(game.dispose);
      expect(game.outcome, Outcome.playing, reason: _frozen);
      expect((game.seed, game.started), (6, false), reason: _frozen);
      expect(stats.stats.of('klondike', 'draw1'), (
        played: 0,
        won: 0,
        drawn: 0,
        bestMs: null,
      ));
      expect(stats.stats.toJson(), isEmpty);
    },
  );
}
