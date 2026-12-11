import 'package:plainsimplegames_core/games/chess/move.dart';
import 'package:test/test.dart';

import 'fixtures.dart';

void main() {
  test('every code below 2^15 is null or encodes back to itself', () {
    var valid = 0;
    for (var code = 0; code < 1 << 15; code++) {
      final move = rules.decodeMove(code);
      if (move == null) continue;
      valid++;
      expect(rules.encodeMove(move), code);
      expect(
        ChessMove(move.from, move.to, promotion: move.promotion).code,
        code,
      );
    }
    // Every from and to that differ, each with no promotion or one of four.
    expect(valid, 64 * 63 * 5);
  });

  test('decodeMove refuses what sheet §5 refuses', () {
    for (final code in [
      -1,
      -(1 << 40),
      1 << 15,
      1 << 31,
      0, // a1–a1
      12 | 12 << 6, // e2–e2
      12 | 28 << 6 | 5 << 12,
      12 | 28 << 6 | 7 << 12,
    ]) {
      expect(rules.decodeMove(code), isNull, reason: '$code');
    }
  });

  test('the sheet examples', () {
    expect(uci('e2e4').code, 1804);
    expect(uci('g1f3').code, 1350);
    expect(uci('e1g1').code, 388);
    expect(uci('e7e8q').code, 20276);
    final promotion = rules.decodeMove(20276)!;
    expect(
      (promotion.from, promotion.to, promotion.promotion),
      (52, 60, promoteToQueen),
    );
  });
}
