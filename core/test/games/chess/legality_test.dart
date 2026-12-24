import 'package:plainsimplegames_core/games/chess/fen.dart';
import 'package:plainsimplegames_core/games/chess/move.dart';
import 'package:plainsimplegames_core/games/chess/pieces.dart';
import 'package:test/test.dart';

import 'fixtures.dart';

/// Expects exactly [legal] of [moves] (UCI) to be legal in the position of [fen].
void _check(String fen, {String legal = '', String illegal = ''}) {
  final s = fromFen(fen);
  for (final m in legal.split(' ').where((m) => m.isNotEmpty)) {
    expect(rules.isLegal(s, uci(m)), isTrue, reason: '$m legal in $fen');
  }
  for (final m in illegal.split(' ').where((m) => m.isNotEmpty)) {
    expect(rules.isLegal(s, uci(m)), isFalse, reason: '$m illegal in $fen');
  }
}

const _castling = 'r3k2r/8/8/8/8/8/8/R3K2R w KQkq - 0 1';

void main() {
  group('castling', () {
    test('each right allows its own castling', () {
      _check(_castling, legal: 'e1g1 e1c1');
      _check(_castling.replaceFirst(' w ', ' b '), legal: 'e8g8 e8c8');
      _check(
        'r3k2r/8/8/8/8/8/8/R3K2R w Qk - 0 1',
        legal: 'e1c1',
        illegal: 'e1g1',
      );
      _check(
        'r3k2r/8/8/8/8/8/8/R3K2R b Qk - 0 1',
        legal: 'e8g8',
        illegal: 'e8c8',
      );
    });

    test('castling moves the rook too', () {
      final s = play(fromFen(_castling), 'e1g1');
      expect((s.board[5], s.board[6], s.board[7]), (rook, king, empty));
      final t = play(s, 'e8c8');
      expect(
        (t.board[56], t.board[58], t.board[59]),
        (empty, black | king, black | rook),
      );
      expect(t.castling, 0);
    });

    test('not out of check, through check or into check', () {
      _check(
        'r3k2r/8/8/8/4r3/8/8/R3K2R w KQkq - 0 1',
        legal: 'e1f1',
        illegal: 'e1g1 e1c1',
      );
      _check(
        'r3k2r/8/8/8/8/5r2/8/R3K2R w KQkq - 0 1',
        legal: 'e1c1',
        illegal: 'e1g1',
      );
      _check(
        'r3k2r/8/8/8/8/3r4/8/R3K2R w KQkq - 0 1',
        legal: 'e1g1',
        illegal: 'e1c1',
      );
      _check(
        'r3k2r/8/8/8/8/6r1/8/R3K2R w KQkq - 0 1',
        legal: 'e1c1',
        illegal: 'e1g1',
      );
      _check(
        'r3k2r/8/8/8/8/2r5/8/R3K2R w KQkq - 0 1',
        legal: 'e1g1',
        illegal: 'e1c1',
      );
    });

    test('an attacked rook or b1 does not stop it (near miss)', () {
      _check('r3k2r/8/8/8/8/1r5r/8/R3K2R w KQkq - 0 1', legal: 'e1g1 e1c1');
    });

    test('every square between empty', () {
      _check('r3k2r/8/8/8/8/8/8/RN2K1NR w KQkq - 0 1', illegal: 'e1g1 e1c1');
      _check('r3k2r/8/8/8/8/8/8/R2QKB1R w KQkq - 0 1', illegal: 'e1g1 e1c1');
    });

    test('a rook captured on its home square takes its right', () {
      final s = play(fromFen('r3k2r/8/8/8/8/8/6b1/R3K2R b KQkq - 0 1'), 'g2h1');
      expect(s.castling, whiteQueenSide | blackKingSide | blackQueenSide);
      final t = play(fromFen(_castling), 'a1a8');
      expect(t.castling, whiteKingSide | blackKingSide);
    });

    test('a king or rook that moves and comes back has lost the right', () {
      final rookBack = playAll(fromFen(_castling), 'h1h2 a8b8 h2h1 b8a8');
      _check(fenOf(rookBack.toBoard()), legal: 'e1c1', illegal: 'e1g1');
      final kingBack = playAll(fromFen(_castling), 'e1d1 a8b8 d1e1 b8a8');
      expect(kingBack.castling, blackKingSide);
    });
  });

  group('en passant', () {
    const before = '4k3/4p3/8/3P4/8/8/8/4K3 b - - 0 1';

    test('right after the double step, and it takes the pawn', () {
      final s = play(fromFen(before), 'e7e5');
      expect(s.enPassant, squareNamed('e6'));
      final t = play(s, 'd5e6');
      expect(t.board[squareNamed('e5')], empty);
      expect(t.board[squareNamed('e6')], pawn);
    });

    test('not a move later', () {
      final s = playAll(fromFen(before), 'e7e5 e1e2 e8e7');
      expect(s.enPassant, -1);
      expect(rules.isLegal(s, uci('d5e6')), isFalse);
    });

    test('no en-passant square without a pawn beside the one that moved', () {
      final s = play(
        rules.start(twoPlayers, rules.deal(twoPlayers, 0)),
        'e2e4',
      );
      expect(s.enPassant, -1);
    });

    test('not when both pawns leaving the rank expose the king', () {
      final s = play(fromFen('7k/2p5/8/KP5r/8/8/8/8 b - - 0 1'), 'c7c5');
      expect(
        s.enPassant,
        squareNamed('c6'),
        reason: 'a pinned pawn still counts (§3)',
      );
      expect(rules.isLegal(s, uci('b5c6')), isFalse);
      expect(rules.isLegal(s, uci('b5b6')), isTrue);
    });

    test('a pinned pawn: off the pin line no, along it yes', () {
      final off = play(fromFen('7k/1b2p3/8/3P4/8/5K2/8/8 b - - 0 1'), 'e7e5');
      expect(off.enPassant, squareNamed('e6'));
      expect(rules.isLegal(off, uci('d5e6')), isFalse);
      expect(rules.isLegal(off, uci('d5d6')), isFalse);
      final along = play(fromFen('7k/4pb2/8/3P4/8/1K6/8/8 b - - 0 1'), 'e7e5');
      expect(rules.isLegal(along, uci('d5e6')), isTrue);
    });

    test('it may take the pawn that gives check', () {
      final s = play(fromFen('4k3/4p3/8/3P4/3K4/8/8/8 b - - 0 1'), 'e7e5');
      expect(rules.inCheck(s), isTrue);
      expect(rules.isLegal(s, uci('d5e6')), isTrue);
      expect(rules.isLegal(s, uci('d5d6')), isFalse);
    });
  });

  group('pins and checks', () {
    test('a pinned knight cannot move', () {
      _check(
        '4k3/4r3/8/8/8/8/4N3/4K3 w - - 0 1',
        legal: 'e1d1',
        illegal: 'e2c3 e2g3 e2d4 e2c1',
      );
    });

    test('a pinned rook slides along the pin, up to the pinner', () {
      _check(
        '4k3/4r3/8/8/8/8/4R3/4K3 w - - 0 1',
        legal: 'e2e5 e2e7',
        illegal: 'e2d2 e2h2',
      );
    });

    test('a pinned bishop may take its pinner', () {
      _check(
        // The pawn on h7 keeps this from being a draw by too few pieces (§6).
        '4k3/7p/8/b7/8/8/3B4/4K3 w - - 0 1',
        legal: 'd2a5 d2c3 d2b4',
        illegal: 'd2e3 d2c1 d2e1',
      );
    });

    test('in check: block, capture or step away; nothing else', () {
      _check(
        '4k3/8/8/8/1b6/8/2P5/R3K1N1 w - - 0 1',
        legal: 'c2c3 e1e2 e1f2 e1d1',
        illegal: 'g1f3 a1a2 c2c4 e1d2',
      );
    });

    test('the king never steps next to the other king or into an attack', () {
      _check(
        // The pawn on a2 keeps this from being a draw by too few pieces (§6).
        '8/8/8/3k4/8/3K4/P7/8 w - - 0 1',
        legal: 'd3d2 d3c3 d3e3',
        illegal: 'd3d4 d3c4 d3e4',
      );
    });
  });

  group('promotion', () {
    test('a pawn reaching the last rank needs a piece, any of four', () {
      _check(
        '1r2k3/P7/8/8/8/8/8/4K3 w - - 0 1',
        legal: 'a7a8q a7a8r a7a8b a7a8n a7b8q a7b8n',
        illegal: 'a7a8 a7b8',
      );
    });

    test('a piece on any other move makes it illegal', () {
      _check(
        '4k3/8/8/8/8/8/P7/4K3 w - - 0 1',
        legal: 'a2a3 e1e2',
        illegal: 'a2a3q a2a4n e1e2q',
      );
    });

    test('the pawn becomes the piece chosen', () {
      for (final (letter, type) in [
        ('q', queen),
        ('r', rook),
        ('b', bishop),
        ('n', knight),
      ]) {
        final s = play(
          fromFen('4k3/P7/8/8/8/8/8/4K3 w - - 0 1'),
          'a7a8$letter',
        );
        expect(s.board[56], type);
        expect(s.quiet, 0);
      }
    });
  });

  group('the wrong piece or no move', () {
    test("the other side's piece, an empty square, an invalid code", () {
      final s = rules.start(twoPlayers, rules.deal(twoPlayers, 0));
      expect(rules.isLegal(s, uci('e7e5')), isFalse);
      expect(rules.isLegal(s, uci('e3e4')), isFalse);
      expect(rules.isLegal(s, -1 as ChessMove), isFalse);
      expect(rules.isLegal(s, (1 << 15 | 1804) as ChessMove), isFalse);
      expect(rules.isLegal(s, (12 | 12 << 6) as ChessMove), isFalse);
      expect(rules.legalMoves(s), hasLength(20));
    });
  });

  group('nothing is legal once the game is over', () {
    void none(String fen, {String wouldMove = ''}) {
      final s = fromFen(fen);
      expect(rules.legalMoves(s), isEmpty, reason: fen);
      for (final m in wouldMove.split(' ').where((m) => m.isNotEmpty)) {
        expect(rules.isLegal(s, uci(m)), isFalse, reason: '$m in $fen');
      }
    }

    test('after mate and stalemate', () {
      none('rnb1kbnr/pppp1ppp/8/4p3/6Pq/5P2/PPPPP2P/RNBQKBNR w KQkq - 1 3');
      none('7k/5Q2/6K1/8/8/8/8/8 b - - 0 1');
    });

    test('after fifty moves and with not enough pieces, though the board allows moves', () {
      none('4k3/8/8/8/8/8/8/R3K3 w - - 100 80', wouldMove: 'e1e2 a1a8');
      _check('4k3/8/8/8/8/8/8/R3K3 w - - 99 80', legal: 'e1e2 a1a8');
      none('4k3/8/8/8/8/8/8/4K3 w - - 0 1', wouldMove: 'e1e2');
    });

    test('after the third repetition', () {
      final start = rules.start(twoPlayers, rules.deal(twoPlayers, 0));
      final s = playAll(start, 'g1f3 g8f6 f3g1 f6g8 g1f3 g8f6 f3g1 f6g8');
      expect(rules.legalMoves(s), isEmpty);
      expect(rules.isLegal(s, uci('g1f3')), isFalse);
    });
  });
}
