import 'package:plainsimplegames_core/games/chess/fen.dart';
import 'package:plainsimplegames_core/games/chess/pieces.dart';
import 'package:test/test.dart';

import 'fixtures.dart';

String _roundTrip(String fen) {
  final fullmove = int.parse(fen.split(' ').last);
  return fenOf(boardFromFen(fen), fullmove: fullmove);
}

void main() {
  group('parse and print', () {
    test('the start position and the perft positions come back as written', () {
      for (final p in perftPositions) {
        expect(_roundTrip(p.fen), p.fen, reason: p.name);
      }
      expect(
        _roundTrip('4k3/8/8/8/8/8/8/R3K3 b - - 37 90'),
        '4k3/8/8/8/8/8/8/R3K3 b - - 37 90',
      );
    });

    test('the board is read rank 8 first, a-file first', () {
      final b = boardFromFen(startFen);
      expect(b.squares.toList(), startSquares);
      expect(b.whiteToMove, isTrue);
      expect(b.castling, allCastling);
      expect(b.enPassant, -1);
      expect(b.quiet, 0);
      final c = boardFromFen('4k3/8/8/8/8/8/8/R3K3 b Q - 5 9');
      expect(c.squares[0], rook);
      expect(c.squares[60], black | king);
      expect((c.whiteToMove, c.castling, c.quiet), (false, whiteQueenSide, 5));
    });

    test('an en-passant square with a pawn beside it is kept', () {
      const fen = '4k3/8/8/3pP3/8/8/8/4K3 w - d6 0 2';
      expect(_roundTrip(fen), fen);
      expect(boardFromFen(fen).enPassant, squareNamed('d6'));
    });

    test('square names', () {
      expect(squareName(0), 'a1');
      expect(squareName(63), 'h8');
      expect(squareNamed('e4'), 28);
      for (var s = 0; s < 64; s++) {
        expect(squareNamed(squareName(s)), s);
      }
      for (final bad in ['', 'e', 'e9', 'i1', 'e44', 'E4']) {
        expect(squareNamed(bad), -1, reason: bad);
      }
    });
  });

  group('brought into the form the board keeps (§3)', () {
    test('a castling right without its king and rook at home is dropped', () {
      expect(
        boardFromFen('r3k3/8/8/8/8/8/8/4K2R w KQkq - 0 1').castling,
        whiteKingSide | blackQueenSide,
      );
      expect(
        boardFromFen('r3k2r/8/8/8/8/8/8/R2K3R w KQkq - 0 1').castling,
        blackKingSide | blackQueenSide,
      );
    });

    test('an en-passant square with no pawn beside is dropped', () {
      expect(boardFromFen('4k3/8/8/3p4/8/8/8/4K3 w - d6 0 2').enPassant, -1);
    });
  });

  group('refusals', () {
    const good = '4k3/8/8/8/8/8/8/R3K3 w - - 0 1';

    void refuse(String fen) {
      expect(() => boardFromFen(fen), throwsFormatException, reason: fen);
    }

    test('the wrong number of fields, ranks and files', () {
      refuse('');
      refuse('4k3/8/8/8/8/8/8/R3K3 w - - 0');
      refuse('$good extra');
      refuse('4k3/8/8/8/8/8/R3K3 w - - 0 1');
      refuse('4k3/8/8/8/8/8/8/8/R3K3 w - - 0 1');
      refuse('4k3/8/8/8/8/8/8/R2K3 w - - 0 1');
      refuse('4k3/8/8/8/8/8/8/R4K3 w - - 0 1');
      refuse('4k4/8/8/8/8/8/8/R3K3 w - - 0 1');
      refuse('4k3/8/8/8/8/8/8/R0K3 w - - 0 1');
    });

    test('a letter that is not a piece', () {
      refuse('4k3/8/8/8/8/8/8/R3K2X w - - 0 1');
      refuse('4k3/8/8/8/8/8/8/R3K2  w - - 0 1');
    });

    test('anything but one king per side', () {
      refuse('8/8/8/8/8/8/8/R3K3 w - - 0 1');
      refuse('4k3/8/8/8/8/8/8/4K3 w - - 0 1'.replaceFirst('4k3', '8'));
      refuse('4k2k/8/8/8/8/8/8/R3K3 w - - 0 1');
      refuse('4k3/8/8/8/8/8/8/R3K2K w - - 0 1');
    });

    test('a pawn on the first or last rank', () {
      refuse('P3k3/8/8/8/8/8/8/4K3 w - - 0 1');
      refuse('4k3/8/8/8/8/8/8/p3K3 w - - 0 1');
    });

    test('the side to move, castling, en passant and the clocks', () {
      refuse(good.replaceFirst(' w ', ' x '));
      refuse(good.replaceFirst(' w ', ' W '));
      refuse(good.replaceFirst(' - ', ' X '));
      refuse(good.replaceFirst(' - ', ' KK '));
      refuse('4k3/8/8/8/8/8/8/R3K3 w - e3 0 1');
      refuse('4k3/8/8/3pP3/8/8/8/4K3 w - e6 0 1');
      refuse('4k3/8/8/3pP3/8/8/8/4K3 w - d3 0 1');
      refuse('4k3/8/8/3pP3/8/8/8/4K3 w - z9 0 1');
      refuse(good.replaceFirst('- 0 1', '- -1 1'));
      refuse(good.replaceFirst('- 0 1', '- x 1'));
      refuse(good.replaceFirst('- 0 1', '- 0 0'));
      refuse(good.replaceFirst('- 0 1', '- 0 y'));
    });

    test('the side not to move in check', () {
      refuse('4k3/8/8/8/8/8/8/4RK2 w - - 0 1');
      refuse('4k3/8/8/8/8/8/8/3rK3 b - - 0 1');
      expect(boardFromFen('4k3/8/8/8/8/8/8/3rK3 w - - 0 1'), isNotNull);
    });
  });
}
