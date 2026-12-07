import 'package:plainsimplegames_core/games/mines/move.dart';
import 'package:test/test.dart';

import 'fixtures.dart';

void main() {
  test('the codes of sheet §5', () {
    expect(rules.encodeMove(const MinesMove.reveal(40)), 160);
    expect(rules.encodeMove(const MinesMove.flag(40, on: true)), 8353);
    expect(rules.encodeMove(const MinesMove.flag(40, on: false)), 161);
    expect(rules.encodeMove(const MinesMove.chord(40)), 162);
    final flag = rules.decodeMove(8353)!;
    expect((flag.kind, flag.cell, flag.on), (MinesMoveKind.flag, 40, true));
  });

  test('decodeMove refuses every code that is not a move', () {
    for (final code in [
      -1,
      1 << 14,
      1 << 40,
      3, // kind 3
      3 | 40 << 2,
      1600 << 2, // cell 1600
      2047 << 2 | 1,
      1 << 13, // bit 13 on reveal
      1 << 13 | 162, // and on chord
    ]) {
      expect(rules.decodeMove(code), isNull, reason: '$code');
    }
  });

  test('every code below 2^14 decodes to itself or null; 6,400 are moves', () {
    var valid = 0;
    for (var code = 0; code < 1 << 14; code++) {
      final move = rules.decodeMove(code);
      if (move == null) continue;
      valid++;
      expect(rules.encodeMove(move), code);
      final again = switch (move.kind) {
        MinesMoveKind.reveal => MinesMove.reveal(move.cell),
        MinesMoveKind.flag => MinesMove.flag(move.cell, on: move.on),
        MinesMoveKind.chord => MinesMove.chord(move.cell),
      };
      expect(again, move);
    }
    // 1,600 cells × reveal, flag on, flag off, chord.
    expect(valid, 6400);
  });
}
