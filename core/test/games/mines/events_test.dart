import 'package:plainsimplegames_core/games/mines/events.dart';
import 'package:plainsimplegames_core/games/mines/move.dart';
import 'package:test/test.dart';

import 'fixtures.dart';

final _start = board('''
  *.*..
  .....
  .....
  .....
  .....
''');

List<MinesEvent> _events(List<MinesMove> moves) {
  final before = playAll(_start, moves.sublist(0, moves.length - 1));
  return events(before, play(before, moves.last));
}

void main() {
  test('one cell, then an area', () {
    expect(_events([const MinesMove.reveal(1)]), [
      const MinesEvent.revealed(1),
    ]);
    // Every safe cell but 1, which no 0 touches.
    expect(_events([const MinesMove.reveal(24)]), [
      const MinesEvent.revealed(22),
    ]);
  });

  test('flag on and off', () {
    const on = MinesMove.flag(7, on: true);
    expect(_events([on]), [const MinesEvent.flagged(7, on: true)]);
    expect(_events([on, const MinesMove.flag(7, on: false)]), [
      const MinesEvent.flagged(7, on: false),
    ]);
  });

  test('a mine: the cells opened, then the explosion', () {
    expect(_events([const MinesMove.reveal(2)]), [
      const MinesEvent.revealed(1),
      const MinesEvent.exploded(2),
    ]);
  });

  test('the last safe cell wins', () {
    expect(_events([const MinesMove.reveal(24), const MinesMove.reveal(1)]), [
      const MinesEvent.revealed(1),
      const MinesEvent.won(),
    ]);
  });
}
