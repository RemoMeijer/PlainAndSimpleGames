import 'package:flutter_test/flutter_test.dart';
import 'package:plainsimplegames/games/chess/side_row.dart';
import 'package:plainsimplegames_core/games/chess/fen.dart';
import 'package:plainsimplegames_core/games/chess/options.dart';
import 'package:plainsimplegames_core/games/chess/pieces.dart';

ChessMaterial _of(String fen) => ChessMaterial.of(boardFromFen(fen).squares);

void main() {
  test('nothing is captured at the start', () {
    final m = _of(startFen);
    expect(m.takenFromBlack, isEmpty);
    expect(m.takenFromWhite, isEmpty);
    expect(m.balance, 0);
    expect(m.aheadOf(ChessSide.white), 0);
    expect(m.aheadOf(ChessSide.black), 0);
  });

  test('the missing pieces, most valuable first, and who is ahead', () {
    // Black lost its queen, a knight and three pawns; White a rook and a bishop.
    final m = _of('r1b1kbnr/pp3ppp/8/8/8/8/PPPPPPPP/1NBQK1NR w Kkq - 0 1');
    expect(m.capturedBy(ChessSide.white), [
      black | queen,
      black | knight,
      black | pawn,
      black | pawn,
      black | pawn,
    ]);
    expect(m.capturedBy(ChessSide.black), [rook, bishop]);
    // 9 + 3 + 3 against 5 + 3.
    expect(m.balance, 7);
    expect(m.aheadOf(ChessSide.white), 7);
    expect(m.aheadOf(ChessSide.black), 0);
  });

  test('a promoted pawn is not counted as captured', () {
    // White has two queens and seven pawns: the eighth pawn became the second queen.
    final m = _of('4k3/8/8/8/8/8/PPPPPPP1/QQ2K3 w - - 0 1');
    expect(m.capturedBy(ChessSide.black), [
      rook,
      rook,
      bishop,
      bishop,
      knight,
      knight,
    ]);
    expect(
      m.capturedBy(ChessSide.white).where((p) => p & 7 == pawn),
      hasLength(8),
    );
    expect(m.balance, 18 + 7);
  });
}
