import 'package:flutter_test/flutter_test.dart';
import 'package:plainsimplegames/games/mines/sounds.dart';
import 'package:plainsimplegames/platform/sound.dart';
import 'package:plainsimplegames_core/games/mines/events.dart';

void main() {
  test('each event maps to its clip (mines.md §6)', () {
    expect(eventSound(const MinesEvent.revealed(1)), SoundEffect.flip);
    expect(eventSound(const MinesEvent.revealed(9)), SoundEffect.deal);
    expect(
      eventSound(const MinesEvent.flagged(3, on: true)),
      SoundEffect.place,
    );
    expect(
      eventSound(const MinesEvent.flagged(3, on: false)),
      SoundEffect.place,
    );
    expect(eventSound(const MinesEvent.exploded(3)), SoundEffect.cant);
    expect(eventSound(const MinesEvent.won()), SoundEffect.win);
  });
}
