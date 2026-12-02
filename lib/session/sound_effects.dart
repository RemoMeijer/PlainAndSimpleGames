import '../platform/sound.dart';
import 'settings.dart';

/// The one place app code plays a sound: only while the player has sound on (docs/look.md §8.6,
/// app-wide). The setting is read at each play, so turning it off silences the next sound.
final class SoundEffects {
  SoundEffects(this._settings, [Sound? sound]) : _sound = sound ?? Sound();

  final SettingsController _settings;
  final Sound _sound;

  void play(SoundEffect effect) {
    if (_settings.settings.sound) _sound.play(effect);
  }
}
