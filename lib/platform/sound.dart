import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// The clips of docs/look.md §11, each with the number of its variants in `assets/sounds/`
/// (`place_1.wav` … `place_3.wav`; a clip without variants is just `deal.wav`).
enum SoundEffect {
  place(3),
  flip(2),
  deal(1),
  cant(1),
  press(1),
  win(1);

  const SoundEffect(this.variants);

  final int variants;

  /// Every file name this clip plays, in the order [Sound.play] takes them.
  List<String> get files => variants == 1
      ? ['$name.wav']
      : [for (var i = 1; i <= variants; i++) '${name}_$i.wav'];
}

/// Plays the short sound effects through the channel `plainsimplegames/sound`.
///
/// The native side (MainActivity.kt: SoundPool; AppDelegate.swift: AVAudioPlayer in the ambient
/// session, which mixes with other audio and obeys the silent switch) preloads every file in
/// `assets/sounds/` when the engine starts, and ignores a name it has not loaded. So no plugin
/// package is needed, and nothing waits for a sound.
///
/// This class knows nothing of the player's settings: play sounds through the session's
/// `SoundEffects`, which does.
class Sound {
  static const _channel = MethodChannel('plainsimplegames/sound');

  final _next = <SoundEffect, int>{};

  /// Starts [effect] and returns at once. Clips with variants take them in turn, so frequent
  /// sounds don't repeat mechanically, the same way on every run.
  void play(SoundEffect effect) {
    final files = effect.files;
    final i = _next[effect] ?? 0;
    _next[effect] = (i + 1) % files.length;
    unawaited(_play(files[i]));
  }

  Future<void> _play(String file) async {
    try {
      await _channel.invokeMethod<void>('play', file);
    } on MissingPluginException {
      // No sound channel on this platform (or in a test): the app plays silently.
    } on PlatformException catch (exception, stack) {
      // A sound is never worth stopping the game for, but a failing player is worth seeing.
      FlutterError.reportError(
        FlutterErrorDetails(
          exception: exception,
          stack: stack,
          library: 'platform',
          context: ErrorDescription('while playing $file'),
        ),
      );
    }
  }
}
