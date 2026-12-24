import 'package:flutter_test/flutter_test.dart';
import 'package:plainsimplegames/games/chess/computer.dart';
import 'package:plainsimplegames_core/games/chess/book.dart';
import 'package:plainsimplegames_core/games/chess/deal.dart';
import 'package:plainsimplegames_core/games/chess/fen.dart';
import 'package:plainsimplegames_core/games/chess/move.dart';
import 'package:plainsimplegames_core/games/chess/options.dart';
import 'package:plainsimplegames_core/games/chess/rules.dart';
import 'package:plainsimplegames_core/games/chess/state.dart';

const _rules = ChessRules();

ChessState _fen(String fen, {ChessSide? human = ChessSide.white}) =>
    ChessState.of(boardFromFen(fen), human: human);

ChessMove _move(String from, String to) =>
    ChessMove(squareNamed(from), squareNamed(to));

int _ms(ChessState state, ChessMove move) =>
    chessPace(state, move).inMilliseconds;

void main() {
  test('the bot moves only when the side to move is not the player\'s', () {
    final white = _fen(startFen);
    expect(chessBotToMove(white), isFalse);
    final reply = _rules.apply(white, _move('e2', 'e4'));
    expect(chessBotToMove(reply), isTrue);
    expect(chessBotToMove(_fen(startFen, human: ChessSide.black)), isTrue);
    // Two players: never, whoever is to move.
    final two = _fen(startFen, human: null);
    expect(chessBotToMove(two), isFalse);
    expect(chessBotToMove(_rules.apply(two, _move('e2', 'e4'))), isFalse);
  });

  test('the stand-in computer plays a legal move', () {
    const options = ChessOptions(
      opponent: ChessOpponent.bot,
      level: 3,
      side: ChessSidePick.white,
    );
    final deal = ChessDeal.dealt(options, 7);
    var state = _rules.start(options, deal);
    for (var ply = 0; ply < 6; ply++) {
      final move = chessComputerMove(options, deal, state);
      expect(_rules.isLegal(state, move), isTrue);
      state = _rules.apply(state, move);
    }
  });

  group('pace (sheet §8.7)', () {
    test(
      'forcing moves are quicker: a capture, a check, a way out of check',
      () {
        const rook = '4k3/8/8/8/8/8/8/R3K3 w - - 0 1';
        expect(_ms(_fen(rook), _move('a1', 'a2')), inInclusiveRange(900, 1500));
        expect(_ms(_fen(rook), _move('a1', 'a8')), inInclusiveRange(500, 800));
        const capture = '4k3/8/8/8/8/8/p7/R3K3 w - - 0 1';
        expect(
          _ms(_fen(capture), _move('a1', 'a2')),
          inInclusiveRange(500, 800),
        );
        const enPassant = '4k3/8/8/3pP3/8/8/8/4K3 w - d6 0 2';
        expect(
          _ms(_fen(enPassant), _move('e5', 'd6')),
          inInclusiveRange(500, 800),
        );
        const inCheck = '4k3/8/8/8/8/8/8/r3K3 w - - 0 1';
        expect(
          _ms(_fen(inCheck), _move('e1', 'e2')),
          inInclusiveRange(500, 800),
        );
      },
    );

    test('the same position and move wait the same; others vary', () {
      final start = _fen(startFen);
      final moves = _rules.legalMoves(start);
      final known = {for (final m in chessBook.movesAt(start.key)) m.move};
      final waits = {for (final m in moves) _ms(start, m)};
      for (final m in moves) {
        expect(_ms(start, m), _ms(start, m));
        // An opening move from the book comes quickly too.
        expect(
          _ms(start, m),
          known.contains(m)
              ? inInclusiveRange(500, 800)
              : inInclusiveRange(900, 1500),
        );
      }
      expect(known, contains(_move('e2', 'e4')));
      expect(waits.length, greaterThan(5));
    });
  });
}
