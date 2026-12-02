import 'package:plainsimplegames/platform/sound.dart';

/// A [Sound] that records what it was asked to play, instead of playing it.
final class FakeSound implements Sound {
  final played = <SoundEffect>[];

  @override
  void play(SoundEffect effect) => played.add(effect);
}
