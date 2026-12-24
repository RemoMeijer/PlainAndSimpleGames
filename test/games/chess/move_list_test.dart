import 'package:flutter_test/flutter_test.dart';
import 'package:plainsimplegames/games/chess/move_list.dart';
import 'package:plainsimplegames/games/chess/move_log.dart';
import 'package:plainsimplegames/l10n/app_localizations_en.dart';
import 'package:plainsimplegames_core/games/chess/fen.dart';
import 'package:plainsimplegames_core/games/chess/move.dart';
import 'package:plainsimplegames_core/games/chess/rules.dart';
import 'package:plainsimplegames_core/games/chess/state.dart';

const _rules = ChessRules();
final _l10n = AppLocalizationsEn();
final _start = ChessState.of(boardFromFen(startFen), human: null);

ChessState _play(ChessState state, String moves) {
  var s = state;
  for (final m in moves.split(' ')) {
    final move = ChessMove(
      squareNamed(m.substring(0, 2)),
      squareNamed(m.substring(2, 4)),
      promotion: m.length > 4 ? promoteToQueen : 0,
    );
    expect(_rules.isLegal(s, move), isTrue, reason: m);
    s = _rules.apply(s, move);
  }
  return s;
}

void main() {
  // Captures, castling both ways, a named file, a promotion that takes, check and mate.
  const game =
      'e2e4 d7d5 e4d5 c7c6 d5c6 c8g4 c6b7 b8d7 b7a8q d8a8 g1f3 e8d8 f1e2 g4f3 e1g1 '
      'd8c8 e2f3 a8f3 d1f3 g8f6 f3a8';

  List<String> written(ChessMoveLog log) => [
    for (final n in log.notes) chessMoveText(_l10n, n),
  ];

  test('moves are printed as chess players write them', () {
    final log = ChessMoveLog()..follow(_play(_start, game));
    expect(
      written(log).join(' '),
      'e4 d5 exd5 c6 dxc6 Bg4 cxb7 Nd7 bxa8=Q Qxa8 Nf3 Kd8 Be2 Bxf3 O-O '
      'Kc8 Bxf3 Qxf3 Qxf3 Ngf6 Qa8+',
    );
  });

  test('a screen reader hears them in words', () {
    final log = ChessMoveLog()..follow(_play(_start, game));
    String at(int ply) => chessMoveLabel(_l10n, log.notes[ply], ply);
    expect(at(0), '1, white: pawn e2 to e4');
    expect(at(8), '5, white: pawn b7 takes a8, becomes a queen');
    expect(at(9), '5, black: queen d8 takes a8');
    expect(at(14), '8, white: castles king side');
    expect(at(20), '11, white: queen f3 to a8, check');
    final mate = _play(_start, 'f2f3 e7e5 g2g4 d8h4');
    log.follow(mate);
    expect(at(3), '2, black: queen d8 to h4, checkmate');
  });

  test('the log follows moves, undos and other games as a fresh one would', () {
    final log = ChessMoveLog();
    final states = [_start];
    for (final m in game.split(' ')) {
      states.add(_play(states.last, m));
    }
    void follows(ChessState state) {
      log.follow(state);
      expect(written(log), written(ChessMoveLog()..follow(state)));
      expect(log.notes, hasLength(state.ply));
    }

    for (final i in [0, 1, 2, 5, 3, 21, 19, 20, 0, 9]) {
      follows(states[i]);
    }
    // Another game that starts the same, then parts.
    follows(_play(states[4], 'd2d4 d8d5'));
    follows(states[6]);
    final notes = log.notes;
    log.follow(states[6]);
    expect(log.notes, same(notes), reason: 'nothing changed');
  });
}
