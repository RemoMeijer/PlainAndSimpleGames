import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:plainsimplegames/platform/sound.dart';
import 'package:plainsimplegames/platform/storage.dart';
import 'package:plainsimplegames/session/settings.dart';
import 'package:plainsimplegames/session/sound_effects.dart';

import '../platform/fake_sound.dart';

void main() {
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
}
