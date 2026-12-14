import 'package:flutter_test/flutter_test.dart';
import 'package:plainsimplegames/games/chess/sounds.dart';
import 'package:plainsimplegames/platform/sound.dart';
import 'package:plainsimplegames_core/engine/rules.dart';
import 'package:plainsimplegames_core/games/chess/events.dart';
import 'package:plainsimplegames_core/games/chess/fen.dart';
import 'package:plainsimplegames_core/games/chess/move.dart';
import 'package:plainsimplegames_core/games/chess/options.dart';
import 'package:plainsimplegames_core/games/chess/pieces.dart';
import 'package:plainsimplegames_core/games/chess/rules.dart';
import 'package:plainsimplegames_core/games/chess/state.dart';

const _rules = ChessRules();

List<SoundEffect> _sounds(String fen, ChessMove move, {ChessSide? human}) {
  final before = ChessState.of(boardFromFen(fen), human: human);
  return moveSounds(before, move, _rules.apply(before, move));
}

ChessMove _move(String from, String to, {int promotion = 0}) =>
    ChessMove(squareNamed(from), squareNamed(to), promotion: promotion);

void main() {
  test('each event maps to its clip (chess.md §7)', () {
    expect(eventSound(const ChessEvent.moved(12, 28)), SoundEffect.place);
    expect(eventSound(const ChessEvent.captured(28, pawn)), SoundEffect.place);
    expect(eventSound(const ChessEvent.castled(7, 5)), SoundEffect.place);
    expect(eventSound(const ChessEvent.promoted(60, queen)), SoundEffect.flip);
    expect(eventSound(const ChessEvent.check()), isNull);
    expect(
      eventSound(const ChessEvent.ended(Outcome.won, ChessEnd.checkmate)),
      SoundEffect.win,
    );
    expect(
      eventSound(const ChessEvent.ended(Outcome.lost, ChessEnd.checkmate)),
      isNull,
    );
    expect(
      eventSound(const ChessEvent.ended(Outcome.drawn, ChessEnd.stalemate)),
      isNull,
    );
  });

  test('a move plays each clip once: a capture or a castling is one place', () {
    expect(_sounds(startFen, _move('e2', 'e4')), [SoundEffect.place]);
    expect(_sounds('4k3/8/8/8/8/8/p7/R3K3 w - - 0 1', _move('a1', 'a2')), [
      SoundEffect.place,
    ]);
    expect(_sounds('4k3/8/8/8/8/8/8/4K2R w K - 0 1', _move('e1', 'g1')), [
      SoundEffect.place,
    ]);
    // Promoting by taking: the move, then the flip.
    expect(
      _sounds(
        '3r3k/4P3/8/8/8/8/8/4K3 w - - 0 1',
        _move('e7', 'd8', promotion: promoteToQueen),
      ),
      [SoundEffect.place, SoundEffect.flip],
    );
    // A mate the player gives wins; one the player gets is only the move.
    const mate = '6k1/5ppp/8/8/8/8/8/R5K1 w - - 0 1';
    expect(_sounds(mate, _move('a1', 'a8'), human: ChessSide.white), [
      SoundEffect.place,
      SoundEffect.win,
    ]);
    expect(_sounds(mate, _move('a1', 'a8'), human: ChessSide.black), [
      SoundEffect.place,
    ]);
  });
}
