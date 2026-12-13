import 'package:plainsimplegames_core/engine/rules.dart';
import 'package:plainsimplegames_core/games/chess/events.dart';
import 'package:plainsimplegames_core/games/chess/fen.dart';
import 'package:plainsimplegames_core/games/chess/options.dart';
import 'package:plainsimplegames_core/games/chess/pieces.dart';
import 'package:plainsimplegames_core/games/chess/rules.dart';
import 'package:test/test.dart';

import 'fixtures.dart';

/// The events of [move] played on the position of [fen].
List<ChessEvent> _events(String fen, String move, {ChessSide? human}) {
  final before = fromFen(fen, human: human);
  return events(before, uci(move), play(before, move));
}

ChessEvent _moved(String from, String to) =>
    ChessEvent.moved(squareNamed(from), squareNamed(to));

void main() {
  test('a plain move: only the move', () {
    final start = rules.start(twoPlayers, rules.deal(twoPlayers, 0));
    expect(events(start, uci('g1f3'), play(start, 'g1f3')), [
      _moved('g1', 'f3'),
    ]);
  });

  test('a capture: the move, then what it took', () {
    expect(_events('4k3/8/8/3p4/4P3/8/8/4K3 w - - 0 1', 'e4d5'), [
      _moved('e4', 'd5'),
      ChessEvent.captured(squareNamed('d5'), black | pawn),
    ]);
  });

  test('en passant: the pawn is taken from its own square, not the target', () {
    final s = play(fromFen('4k3/4p3/8/3P4/8/8/8/4K3 b - - 0 1'), 'e7e5');
    expect(events(s, uci('d5e6'), play(s, 'd5e6')), [
      _moved('d5', 'e6'),
      ChessEvent.captured(squareNamed('e5'), black | pawn),
    ]);
  });

  test('castling: the king moves, then the rook', () {
    const fen = 'r3k2r/8/8/8/8/8/8/R3K2R w KQkq - 0 1';
    expect(_events(fen, 'e1g1'), [
      _moved('e1', 'g1'),
      ChessEvent.castled(squareNamed('h1'), squareNamed('f1')),
    ]);
    expect(_events(fen, 'e1c1'), [
      _moved('e1', 'c1'),
      ChessEvent.castled(squareNamed('a1'), squareNamed('d1')),
    ]);
    expect(_events(fen.replaceFirst(' w ', ' b '), 'e8c8'), [
      _moved('e8', 'c8'),
      ChessEvent.castled(squareNamed('a8'), squareNamed('d8')),
    ]);
  });

  test('a king stepping one file is not a castling', () {
    expect(_events('r3k2r/8/8/8/8/8/8/R3K2R w KQkq - 0 1', 'e1f1'), [
      _moved('e1', 'f1'),
    ]);
  });

  test('promotion: the piece it became, after a capture it took', () {
    expect(_events('1r2k3/P7/8/8/8/8/8/4K3 w - - 0 1', 'a7a8n'), [
      _moved('a7', 'a8'),
      ChessEvent.promoted(squareNamed('a8'), knight),
    ]);
    expect(_events('1r2k3/P7/8/8/8/8/8/4K3 w - - 0 1', 'a7b8q'), [
      _moved('a7', 'b8'),
      ChessEvent.captured(squareNamed('b8'), black | rook),
      ChessEvent.promoted(squareNamed('b8'), queen),
      const ChessEvent.check(),
    ]);
    expect(_events('4k3/7p/8/8/8/8/p7/4K3 b - - 0 1', 'a2a1r'), [
      _moved('a2', 'a1'),
      ChessEvent.promoted(squareNamed('a1'), black | rook),
      const ChessEvent.check(),
    ]);
  });

  test('check: after the move, and only when the move gives it', () {
    const fen = '4k3/8/8/8/8/8/8/R3K3 w - - 0 1';
    expect(_events(fen, 'a1a8'), [
      _moved('a1', 'a8'),
      const ChessEvent.check(),
    ]);
    expect(_events(fen, 'a1a7'), [_moved('a1', 'a7')]);
  });

  test('the end: mate for the player, mate against the player, a draw', () {
    const before =
        'rnbqkbnr/pppp1ppp/8/4p3/6P1/5P2/PPPPP2P/RNBQKBNR b KQkq - 0 2';
    final mate = [_moved('d8', 'h4'), const ChessEvent.check()];
    expect(_events(before, 'd8h4', human: ChessSide.black), [
      ...mate,
      const ChessEvent.ended(Outcome.won, ChessEnd.checkmate),
    ]);
    expect(_events(before, 'd8h4', human: ChessSide.white), [
      ...mate,
      const ChessEvent.ended(Outcome.lost, ChessEnd.checkmate),
    ]);
    expect(_events(before, 'd8h4'), [
      ...mate,
      const ChessEvent.ended(Outcome.won, ChessEnd.checkmate),
    ]);
    expect(_events('7k/8/4Q1K1/8/8/8/8/8 w - - 0 1', 'e6f7'), [
      _moved('e6', 'f7'),
      const ChessEvent.ended(Outcome.drawn, ChessEnd.stalemate),
    ]);
  });

  test('a capture that leaves too few pieces ends the game drawn', () {
    expect(_events('4k3/8/8/8/8/8/4p3/3BK3 w - - 0 1', 'd1e2'), [
      _moved('d1', 'e2'),
      ChessEvent.captured(squareNamed('e2'), black | pawn),
      const ChessEvent.ended(Outcome.drawn, ChessEnd.notEnoughPieces),
    ]);
  });

  test('the third repetition and the fiftieth move end the game', () {
    final start = rules.start(twoPlayers, rules.deal(twoPlayers, 0));
    final before = playAll(start, 'g1f3 g8f6 f3g1 f6g8 g1f3 g8f6 f3g1');
    expect(events(before, uci('f6g8'), play(before, 'f6g8')), [
      _moved('f6', 'g8'),
      const ChessEvent.ended(Outcome.drawn, ChessEnd.repetition),
    ]);
    expect(_events('4k3/8/8/8/8/8/8/R3K3 w - - 99 80', 'e1e2'), [
      _moved('e1', 'e2'),
      const ChessEvent.ended(Outcome.drawn, ChessEnd.fiftyMoves),
    ]);
  });

  test('events compare by what they say', () {
    expect(const ChessEvent.moved(1, 2), equals(const ChessEvent.moved(1, 2)));
    expect(const ChessEvent.moved(1, 2), isNot(const ChessEvent.moved(1, 3)));
    expect(
      const ChessEvent.moved(1, 2).hashCode,
      const ChessEvent.moved(1, 2).hashCode,
    );
  });
}
