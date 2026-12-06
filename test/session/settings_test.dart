import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:plainsimplegames/platform/storage.dart';
import 'package:plainsimplegames/session/settings.dart';
import 'package:plainsimplegames_core/games/klondike/options.dart';
import 'package:plainsimplegames_core/games/klondike/rules.dart';

import 'unreadable.dart';

const _rules = KlondikeRules();
const _three = KlondikeOptions(draw: DrawCount.three);

/// A made-up game's screen preferences: a side, stored by name.
enum _Side { left, right }

final class _SideCodec implements PrefsCodec<_Side> {
  const _SideCodec();

  @override
  String get gameId => 'klondike';

  @override
  _Side get defaults => _Side.right;

  @override
  _Side decode(Object? json) => switch (json) {
    {'side': final String side} => _Side.values.asNameMap()[side] ?? defaults,
    _ => defaults,
  };

  @override
  Object? encode(_Side prefs) => {'side': prefs.name};
}

const _side = _SideCodec();

void main() {
  group('Settings', () {
    test('defaults: sound on, no stored options', () {
      const settings = Settings();
      expect(settings.sound, isTrue);
      expect(settings.options, isEmpty);
    });

    test('survive a JSON round trip', () {
      final settings = const Settings().copyWith(sound: false).withOptions(
        'klondike',
        {'draw': 3},
      );
      final back = Settings.fromJson(jsonDecode(jsonEncode(settings.toJson())));
      expect(back.sound, isFalse);
      expect(back.options, {
        'klondike': {'draw': 3},
      });
    });

    test('the look round trips and falls back to Auto', () {
      expect(const Settings().look, LookSetting.auto);
      for (final look in LookSetting.values) {
        final settings = const Settings(sound: false)
            .copyWith(look: look)
            .withOptions('a', 1);
        final back = Settings.fromJson(
          jsonDecode(jsonEncode(settings.toJson())),
        );
        expect(back.look, look);
        expect(back.sound, isFalse);
        expect(back.options, {'a': 1});
      }
      expect(Settings.fromJson({'look': 'sepia'}).look, LookSetting.auto);
      expect(Settings.fromJson({'look': 3}).look, LookSetting.auto);
      expect(
        Settings.fromJson(const <String, Object?>{}).look,
        LookSetting.auto,
      );
    });

    test('copyWith, withOptions and withPrefs keep the other fields', () {
      final settings = const Settings(sound: false)
          .withOptions('a', 1)
          .withPrefs('a', 'x')
          .withOptions('b', 2)
          .withPrefs('c', 'y')
          .copyWith(look: LookSetting.night);
      expect(settings.sound, isFalse);
      expect(settings.look, LookSetting.night);
      expect(settings.options, {'a': 1, 'b': 2});
      expect(settings.prefs, {'a': 'x', 'c': 'y'});
      expect(() => settings.prefs['d'] = 1, throwsUnsupportedError);
    });

    test('prefs survive a JSON round trip and are left out while empty', () {
      expect(const Settings().prefs, isEmpty);
      expect(const Settings().toJson(), isNot(contains('prefs')));
      final settings = const Settings().withPrefs('klondike', {'deck': 'left'});
      final json = jsonDecode(jsonEncode(settings.toJson()));
      expect(json, {
        'sound': true,
        'options': <String, Object?>{},
        'prefs': {
          'klondike': {'deck': 'left'},
        },
      });
      expect(Settings.fromJson(json).prefs, {
        'klondike': {'deck': 'left'},
      });
    });

    test('prefs that are not a map read as none', () {
      for (final prefs in [7, 'deck', <Object?>[], null]) {
        expect(
          Settings.fromJson({'sound': false, 'prefs': prefs}).prefs,
          isEmpty,
          reason: '$prefs',
        );
      }
    });

    for (final (what, json) in [
      ('null', null),
      ('a list', <Object?>[]),
      ('a number', 3),
      ('a string', 'sound'),
    ]) {
      test('decode $what as the defaults', () {
        final settings = Settings.fromJson(json);
        expect(settings.sound, isTrue);
        expect(settings.options, isEmpty);
      });
    }

    test('a bad value falls back per key, unknown keys are ignored', () {
      final settings = Settings.fromJson({
        'sound': 'off',
        'options': {
          'klondike': {'draw': 3},
        },
        'theme': 'night',
      });
      expect(settings.sound, isTrue);
      expect(settings.options, {
        'klondike': {'draw': 3},
      });
      expect(
        Settings.fromJson({'sound': false, 'options': 7}).options,
        isEmpty,
      );
      expect(Settings.fromJson({'sound': false}).sound, isFalse);
    });
  });

  group('SettingsController', () {
    late AppStorage storage;

    setUp(() {
      storage = AppStorage(Directory.systemTemp.createTempSync('settings'));
    });

    tearDown(() => storage.directory.deleteSync(recursive: true));

    File file() => File('${storage.directory.path}/settings.json');

    test('loads the defaults when there is no file', () async {
      final controller = await SettingsController.load(storage);
      expect(controller.settings.sound, isTrue);
      expect(controller.optionsFor(_rules).draw, DrawCount.one);
      expect(file().existsSync(), isFalse);
    });

    test('loads the defaults from a broken file', () async {
      file().writeAsStringSync('{"sound": fal');
      final controller = await SettingsController.load(storage);
      expect(controller.settings.sound, isTrue);
    });

    test('a file that cannot be read gives the defaults, is reported and never written over', () async {
      const text = '{"sound": false, "options": {}}';
      file().writeAsStringSync(text);
      final errors = reportedErrors();
      final controller = await withUnreadable(
        'settings.json',
        () => SettingsController.load(storage),
      );
      expect(controller.settings.sound, isTrue);
      expect(errors, hasLength(1));

      controller.setOptions(_rules, _three);
      expect(controller.optionsFor(_rules).draw, DrawCount.three);
      // The read waits for any write the change queued.
      await storage.readJson('settings.json');
      expect(file().readAsStringSync(), text);
    });

    test('saves every change, and a new load reads it back', () async {
      final controller = await SettingsController.load(storage);
      var calls = 0;
      controller
        ..addListener(() => calls++)
        ..settings = controller.settings.copyWith(sound: false)
        ..setOptions(_rules, _three);
      expect(calls, 2);
      expect(controller.optionsFor(_rules).draw, DrawCount.three);

      // A read through the same storage waits for the writes queued before it.
      final reloaded = await SettingsController.load(storage);
      expect(reloaded.settings.sound, isFalse);
      expect(reloaded.optionsFor(_rules).draw, DrawCount.three);
      expect(jsonDecode(file().readAsStringSync()), {
        'sound': false,
        'options': {
          'klondike': {'draw': 3},
        },
      });
    });

    test('prefs: the defaults until set, then saved and read back', () async {
      final controller = await SettingsController.load(storage);
      expect(controller.prefsFor(_side), _Side.right);
      var calls = 0;
      controller
        ..addListener(() => calls++)
        ..setPrefs(_side, _Side.left);
      expect(calls, 1);
      expect(controller.prefsFor(_side), _Side.left);
      expect(
        controller.optionsFor(_rules).draw,
        DrawCount.one,
        reason: 'prefs are not options',
      );

      final reloaded = await SettingsController.load(storage);
      expect(reloaded.prefsFor(_side), _Side.left);
      expect(jsonDecode(file().readAsStringSync()), {
        'sound': true,
        'options': <String, Object?>{},
        'prefs': {
          'klondike': {'side': 'left'},
        },
      });
    });

    test('prefs the game no longer reads give its defaults', () async {
      for (final stored in [
        {'side': 'middle'},
        {'side': 3},
        'left',
        7,
      ]) {
        file().writeAsStringSync(
          jsonEncode({
            'prefs': {'klondike': stored},
          }),
        );
        final controller = await SettingsController.load(storage);
        expect(controller.prefsFor(_side), _Side.right, reason: '$stored');
      }
    });

    test('options the rules no longer accept read as the defaults', () async {
      file().writeAsStringSync(
        jsonEncode({
          'options': {
            'klondike': {'draw': 2},
          },
        }),
      );
      final controller = await SettingsController.load(storage);
      expect(controller.optionsFor(_rules).draw, DrawCount.one);
    });
  });
}
