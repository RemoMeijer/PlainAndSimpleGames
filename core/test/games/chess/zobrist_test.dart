import 'package:plainsimplegames_core/engine/rng.dart';
import 'package:plainsimplegames_core/games/chess/pieces.dart';
import 'package:plainsimplegames_core/games/chess/zobrist.dart';
import 'package:test/test.dart';

import 'fixtures.dart';

void main() {
  group('Zobrist keys (§3)', () {
    // Frozen forever: repetition compares these, and the bot's choices are rolled from them.
    test('test vector: the table drawn from the fixed seed', () {
      expect(zobristSeed, 20261211);
      expect(zobristPieces[pawn << 6], 4399636864803381321);
      expect(zobristPieces[(black | king) << 6 | 63], -490111372176639134);
      expect(zobristPieces[0], 0, reason: 'no piece, no key');
      expect(zobristBlackToMove, -3839970435644513604);
      expect(zobristCastling[0], 0);
      expect(zobristCastling[1], 8385558935374935515);
      expect(zobristCastling[allCastling], -5249795838601795073);
      expect(zobristEnPassant[0], -1268333019076339943);
      expect(zobristEnPassant[7], -1095966656765441805);
      expect(
        rules.start(twoPlayers, rules.deal(twoPlayers, 0)).key,
        -983721655176345798,
      );
    });

    test('the table is drawn from Rng in the documented order', () {
      final rng = Rng(zobristSeed);
      final first = rng.nextUint32() << 32 | rng.nextUint32();
      expect(first, zobristPieces[pawn << 6]);
    });

    test('castling keys mix the keys of the single rights', () {
      expect(
        zobristCastling[0xF],
        zobristCastling[1] ^
            zobristCastling[2] ^
            zobristCastling[4] ^
            zobristCastling[8],
      );
    });

    test('the key follows the board, side, rights and en-passant file', () {
      final s = rules.start(twoPlayers, rules.deal(twoPlayers, 0));
      expect(
        s.key,
        positionKey(
          s.board,
          whiteToMove: true,
          castling: allCastling,
          enPassant: -1,
        ),
      );
      final e4 = play(s, 'e2e4');
      expect(e4.key, isNot(s.key));
      // Move order does not matter.
      expect(
        playAll(s, 'g1f3 g8f6 b1c3').key,
        playAll(s, 'b1c3 g8f6 g1f3').key,
      );
    });
  });
}
