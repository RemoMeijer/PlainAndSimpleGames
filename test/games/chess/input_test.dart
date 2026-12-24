import 'package:flutter_test/flutter_test.dart';
import 'package:plainsimplegames/games/chess/input.dart';
import 'package:plainsimplegames/games/chess/motion.dart';
import 'package:plainsimplegames_core/games/chess/fen.dart';
import 'package:plainsimplegames_core/games/chess/move.dart';
import 'package:plainsimplegames_core/games/chess/pieces.dart';
import 'package:plainsimplegames_core/games/chess/rules.dart';
import 'package:plainsimplegames_core/games/chess/state.dart';

const _rules = ChessRules();

ChessState _fen(String fen) => ChessState.of(boardFromFen(fen), human: null);

int _sq(String name) => squareNamed(name);

ChessMove _move(String from, String to, {int promotion = 0}) =>
    ChessMove(_sq(from), _sq(to), promotion: promotion);

/// White's pawn on e7 may promote on e8 or by taking on d8.
const _promotion = '3r3k/4P3/8/8/8/8/8/4K3 w - - 0 1';

void main() {
  final start = ChessMoves.of(_fen(startFen));

  group('tap', () {
    test('a piece of yours selects it, a dot plays the move', () {
      final e2 = tapSquare(start, null, _sq('e2'));
      expect(e2, ChessTap(selected: _sq('e2')));
      expect(start.targets(_sq('e2')), {_sq('e3'), _sq('e4')});
      expect(
        tapSquare(start, _sq('e2'), _sq('e4')),
        ChessTap(move: _move('e2', 'e4')),
      );
    });

    test(
      'the piece again, an empty square or the margin drops the selection',
      () {
        for (final square in [_sq('e2'), _sq('e5'), null]) {
          expect(tapSquare(start, _sq('e2'), square), const ChessTap());
        }
      },
    );

    test('another piece of yours switches', () {
      expect(
        tapSquare(start, _sq('e2'), _sq('g1')),
        ChessTap(selected: _sq('g1')),
      );
    });

    test(
      'a piece that can\'t move refuses: yours blocked, or the opponent\'s',
      () {
        expect(tapSquare(start, null, _sq('a1')), ChessTap(refused: _sq('a1')));
        expect(tapSquare(start, null, _sq('e7')), ChessTap(refused: _sq('e7')));
        expect(
          tapSquare(start, _sq('e2'), _sq('e7')),
          ChessTap(refused: _sq('e7')),
          reason: 'no capture, so the selection goes too',
        );
        expect(tapSquare(start, null, _sq('e4')), const ChessTap());
      },
    );

    test('a pinned piece and one that does not answer a check refuse', () {
      // The e2 knight is pinned by the rook on e8.
      final pinned = ChessMoves.of(_fen('4r2k/8/8/8/8/8/4N3/4K3 w - - 0 1'));
      expect(pinned.canMove(_sq('e2')), isFalse);
      expect(tapSquare(pinned, null, _sq('e2')), ChessTap(refused: _sq('e2')));
      // In check from the rook on e8: only the king may move, the a2 pawn may not.
      final check = ChessMoves.of(_fen('4r2k/8/8/8/8/8/P7/4K3 w - - 0 1'));
      expect(tapSquare(check, null, _sq('a2')), ChessTap(refused: _sq('a2')));
      expect(tapSquare(check, null, _sq('e1')), ChessTap(selected: _sq('e1')));
    });

    test('a capture is a target too', () {
      final moves = ChessMoves.of(
        _fen('rnbqkbnr/ppp1pppp/8/3p4/4P3/8/PPPP1PPP/RNBQKBNR w KQkq - 0 2'),
      );
      expect(moves.targets(_sq('e4')), {_sq('e5'), _sq('d5')});
      expect(
        tapSquare(moves, _sq('e4'), _sq('d5')),
        ChessTap(move: _move('e4', 'd5')),
      );
    });

    test('a pawn reaching the last rank asks for its piece', () {
      final moves = ChessMoves.of(_fen(_promotion));
      expect(moves.targets(_sq('e7')), {_sq('e8'), _sq('d8')});
      expect(
        tapSquare(moves, _sq('e7'), _sq('e8')),
        ChessTap(promotion: (from: _sq('e7'), to: _sq('e8'))),
      );
      expect(
        moves.move(_sq('e7'), _sq('d8'), promotion: promoteToKnight),
        _move('e7', 'd8', promotion: promoteToKnight),
      );
      expect(moves.move(_sq('e7'), _sq('e8')), isNull, reason: 'needs a piece');
    });

    test('once the game is over nothing happens', () {
      // Fool's mate: White is mated.
      final mated = ChessMoves.of(
        _fen('rnb1kbnr/pppp1ppp/8/4p3/6Pq/5P2/PPPPP2P/RNBQKBNR w KQkq - 1 3'),
      );
      expect(mated.any, isFalse);
      expect(tapSquare(mated, null, _sq('e2')), const ChessTap());
      expect(pickUp(mated, _sq('e2')), const ChessTap());
    });
  });

  group('drag', () {
    test('picking up: a piece that may move, a refusal, or nothing', () {
      expect(pickUp(start, _sq('g1')), ChessTap(selected: _sq('g1')));
      expect(pickUp(start, _sq('d1')), ChessTap(refused: _sq('d1')));
      expect(pickUp(start, _sq('d7')), ChessTap(refused: _sq('d7')));
      expect(pickUp(start, _sq('d4')), const ChessTap());
    });

    test('let go on a target it moves, on its square it stays selected, '
        'anywhere else it is refused', () {
      expect(
        dropPiece(start, _sq('g1'), _sq('f3')),
        ChessTap(move: _move('g1', 'f3')),
      );
      expect(
        dropPiece(start, _sq('g1'), _sq('g1')),
        ChessTap(selected: _sq('g1')),
      );
      expect(
        dropPiece(start, _sq('g1'), _sq('g3')),
        ChessTap(refused: _sq('g1')),
      );
      expect(dropPiece(start, _sq('g1'), null), ChessTap(refused: _sq('g1')));
      final moves = ChessMoves.of(_fen(_promotion));
      expect(
        dropPiece(moves, _sq('e7'), _sq('d8')),
        ChessTap(promotion: (from: _sq('e7'), to: _sq('d8'))),
      );
    });
  });

  group('slide', () {
    ChessState play(
      ChessState s,
      String from,
      String to, {
      int promotion = 0,
    }) => _rules.apply(s, _move(from, to, promotion: promotion));

    test('a move slides its piece; a capture fades the piece taken', () {
      final before = _fen(
        'rnbqkbnr/ppp1pppp/8/3p4/4P3/8/PPPP1PPP/RNBQKBNR w KQkq - 0 2',
      );
      final slide = MoveSlide.of(
        before,
        play(before, 'e4', 'd5'),
        _move('e4', 'd5'),
      )!;
      expect(slide.legs.single.piece, pawn);
      expect(
        (slide.legs.single.from, slide.legs.single.to),
        (_sq('e4'), _sq('d5')),
      );
      expect(slide.captured, (piece: black | pawn, square: _sq('d5')));
      expect(slide.hidden, {_sq('d5')});
    });

    test('castling slides the rook too; en passant fades the pawn beside', () {
      final castle = _fen('4k3/8/8/8/8/8/8/R3K2R w KQ - 0 1');
      final short = MoveSlide.of(
        castle,
        play(castle, 'e1', 'g1'),
        _move('e1', 'g1'),
      )!;
      expect(
        [for (final l in short.legs) (l.piece, l.from, l.to)],
        [(king, _sq('e1'), _sq('g1')), (rook, _sq('h1'), _sq('f1'))],
      );
      final passant = _fen('4k3/8/8/3pP3/8/8/8/4K3 w - d6 0 2');
      final taken = MoveSlide.of(
        passant,
        play(passant, 'e5', 'd6'),
        _move('e5', 'd6'),
      )!;
      expect(taken.captured, (piece: black | pawn, square: _sq('d5')));
    });

    test(
      'a promotion slides the pawn; an undo or another game slides nothing',
      () {
        final before = _fen(_promotion);
        final after = play(before, 'e7', 'e8', promotion: promoteToQueen);
        final slide = MoveSlide.of(
          before,
          after,
          _move('e7', 'e8', promotion: promoteToQueen),
        )!;
        expect(slide.legs.single.piece, pawn);
        // Back from after to before, naming the move before it (none here) or this one.
        expect(
          MoveSlide.of(
            after,
            before,
            _move('e7', 'e8', promotion: promoteToQueen),
          ),
          isNull,
        );
        final fresh = _fen(startFen);
        expect(
          MoveSlide.of(after, fresh, _move('e2', 'e4')),
          isNull,
          reason: 'e2 is empty before',
        );
      },
    );
  });
}
