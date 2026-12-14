import 'package:plainsimplegames_core/engine/rules.dart';
import 'package:plainsimplegames_core/games/chess/events.dart';
import 'package:plainsimplegames_core/games/chess/move.dart';
import 'package:plainsimplegames_core/games/chess/state.dart';

import '../../platform/sound.dart';

/// The sounds of [move], played on [before] and giving [after] (docs/games/chess.md §7), each
/// clip once: a capture or a castling is one move with one `place`, and two of the same clip
/// at once would only sound louder.
List<SoundEffect> moveSounds(
  ChessState before,
  ChessMove move,
  ChessState after,
) =>
    {for (final event in events(before, move, after)) ?eventSound(event)}
        .toList();

/// A move, a capture and a castling place; a promotion flips; check has no sound of its own (the
/// king's mark shows it); the end plays `win` when it is won (by the player, or by either side
/// between two players), nothing for a loss or a draw.
SoundEffect? eventSound(ChessEvent event) => switch (event.kind) {
  ChessEventKind.moved ||
  ChessEventKind.captured ||
  ChessEventKind.castled => SoundEffect.place,
  ChessEventKind.promoted => SoundEffect.flip,
  ChessEventKind.check => null,
  ChessEventKind.ended => event.outcome == Outcome.won ? SoundEffect.win : null,
};
