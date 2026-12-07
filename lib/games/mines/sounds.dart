import 'package:plainsimplegames_core/games/mines/events.dart';
import 'package:plainsimplegames_core/games/mines/state.dart';

import '../../platform/sound.dart';

/// The sounds of the move that turned [before] into [after] (docs/games/mines.md §6).
List<SoundEffect> moveSounds(MinesState before, MinesState after) => [
  for (final event in events(before, after)) eventSound(event),
];

/// One cell opening flips, an area deals; a flag places; a mine going off is "can't".
SoundEffect eventSound(MinesEvent event) => switch (event.kind) {
  MinesEventKind.revealed =>
    event.count == 1 ? SoundEffect.flip : SoundEffect.deal,
  MinesEventKind.flagged => SoundEffect.place,
  MinesEventKind.exploded => SoundEffect.cant,
  MinesEventKind.won => SoundEffect.win,
};
