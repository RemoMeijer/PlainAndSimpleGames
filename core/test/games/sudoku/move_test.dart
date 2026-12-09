import 'package:plainsimplegames_core/games/sudoku/move.dart';
import 'package:test/test.dart';

import 'fixtures.dart';

void main() {
  test("the sheet's examples, literally (§5)", () {
    expect(rules.encodeMove(put(0, 5)), 2560);
    expect(rules.encodeMove(erase(40)), 161);
    expect(rules.encodeMove(noteOn(80, 3)), 1858);
    expect(rules.decodeMove(2560), put(0, 5));
    expect(rules.decodeMove(161), erase(40));
    expect(rules.decodeMove(1858), noteOn(80, 3));
  });

  test('fields read back', () {
    final m = noteOff(77, 9);
    expect((m.kind, m.cell, m.number), (SudokuMoveKind.noteOff, 77, 9));
    expect((erase(3).kind, erase(3).number), (SudokuMoveKind.erase, 0));
  });

  test('every code in [0, 2^13) is null or encodes back to itself', () {
    var valid = 0;
    for (var code = 0; code < 1 << 13; code++) {
      final m = rules.decodeMove(code);
      if (m == null) continue;
      valid++;
      expect(rules.encodeMove(m), code);
      expect(m.isValid, isTrue);
    }
    // 81 cells × (9 puts + 1 erase + 9 + 9 notes): every move has exactly one code.
    expect(valid, 81 * 28);
  });

  test('null for everything sheet §5 refuses', () {
    for (final code in [
      -1,
      -2560,
      1 << 13,
      (1 << 13) + 2560,
      1 << 40,
      81 << 2, // put, cell 81
      127 << 2 | 5 << 9, // put, cell 127
      0, // put 0 in cell 0
      10 << 9, // put 10
      15 << 9 | 2, // note 15
      2, // note 0
      3, // note off 0
      1 | 1 << 9, // erase with a number
      1 | 81 << 2, // erase cell 81
    ]) {
      expect(rules.decodeMove(code), isNull, reason: '$code');
      expect(cast(code).isValid, isFalse, reason: '$code');
    }
  });
}
