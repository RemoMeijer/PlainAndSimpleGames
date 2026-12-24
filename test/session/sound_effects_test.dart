import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plainsimplegames/platform/sound.dart';
import 'package:plainsimplegames/platform/storage.dart';
import 'package:plainsimplegames/session/settings.dart';
import 'package:plainsimplegames/session/sound_effects.dart';

import '../platform/fake_sound.dart';

void main() {
  final binding = TestWidgetsFlutterBinding.ensureInitialized();
  late AppStorage storage;

  setUp(() {
    storage = AppStorage(Directory.systemTemp.createTempSync('sound_effects'));
  });

  tearDown(() => storage.directory.deleteSync(recursive: true));

  test('plays while sound is on, and not while it is off', () async {
    final settings = await SettingsController.load(storage);
    final sound = FakeSound();
    final effects = SoundEffects(settings, sound)..play(SoundEffect.place);

    settings.settings = settings.settings.copyWith(sound: false);
    effects
      ..play(SoundEffect.flip)
      ..play(SoundEffect.win);

    settings.settings = settings.settings.copyWith(sound: true);
    effects.play(SoundEffect.deal);

    expect(sound.played, [SoundEffect.place, SoundEffect.deal]);
    // Let the queued settings writes finish before tearDown deletes the folder.
    await storage.readJson('settings.json');
  });

  test('plays nothing while the app is hidden', () async {
    final sound = FakeSound();
    final effects = SoundEffects(await SettingsController.load(storage), sound);
    for (final (state, plays) in [
      (AppLifecycleState.resumed, true),
      (AppLifecycleState.inactive, true),
      (AppLifecycleState.hidden, false),
      (AppLifecycleState.paused, false),
      (AppLifecycleState.hidden, false),
      (AppLifecycleState.inactive, true),
      (AppLifecycleState.resumed, true),
    ]) {
      binding.handleAppLifecycleStateChanged(state);
      sound.played.clear();
      effects.play(SoundEffect.place);
      expect(
        sound.played,
        plays ? [SoundEffect.place] : isEmpty,
        reason: '$state',
      );
    }
  });
}
