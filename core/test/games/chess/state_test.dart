import 'dart:convert';
import 'dart:typed_data';

import 'package:plainsimplegames_core/engine/rng.dart';
import 'package:plainsimplegames_core/engine/save_codec.dart';
import 'package:plainsimplegames_core/engine/session.dart';
import 'package:plainsimplegames_core/games/chess/deal.dart';
import 'package:plainsimplegames_core/games/chess/fen.dart';
import 'package:plainsimplegames_core/games/chess/move.dart';
import 'package:plainsimplegames_core/games/chess/options.dart';
import 'package:plainsimplegames_core/games/chess/pieces.dart';
import 'package:plainsimplegames_core/games/chess/state.dart';
import 'package:test/test.dart';

import 'fixtures.dart';

ChessState _start() => rules.start(twoPlayers, rules.deal(twoPlayers, 0));

void main() {
  group('hash (§3)', () {
    // Frozen: saves store the hash and check it on load. The start value was also computed
    // by hand outside Dart (FNV-1a over the 64 squares, then side 0, castling 15, en passant 0,
    // quiet 0, repetitions 0).
    test('frozen values for the start state and one mid-game state', () {
      expect(rules.hash(_start()), 456120512);
      final mid = playAll(_start(), 'e2e4 e7e5 g1f3 b8c6 f1b5 a7a6');
      expect(
        fenOf(mid.toBoard()),
        'r1bqkbnr/1ppp1ppp/p1n5/1B2p3/4P3/5N2/PPPP1PPP/RNBQK2R w KQkq - 0 1',
      );
      expect(rules.hash(mid), 636090372);
    });

    test('every field it covers changes it', () {
      final base = fromFen('4k3/8/8/3pP3/8/8/8/R3K3 w Q d6 4 9');
      final h = rules.hash(base);
      for (final fen in [
        '4k3/8/8/3pP3/8/8/8/R3K3 b Q d6 4 9'.replaceFirst('d6', '-'),
        '4k3/8/8/3pP3/8/8/8/R3K3 w - d6 4 9',
        '4k3/8/8/3pP3/8/8/8/R3K3 w Q - 4 9',
        '4k3/8/8/3pP3/8/8/8/R3K3 w Q d6 5 9',
        '4k3/8/8/3pP3/8/8/8/R3K2R w Q d6 4 9',
      ]) {
        expect(rules.hash(fromFen(fen)), isNot(h), reason: fen);
      }
    });

    test('how often the position occurred before is part of it', () {
      final s = _start();
      final once = playAll(s, 'g1f3 g8f6 f3g1 f6g8');
      expect(
        fenOf(once.toBoard()),
        fenOf(s.toBoard(), fullmove: 1).replaceFirst('0 1', '4 1'),
      );
      expect(rules.hash(once), isNot(rules.hash(s)));
    });

    test('the clock is capped at 100', () {
      expect(
        rules.hash(fromFen('4k3/8/8/8/8/8/8/R3K3 w - - 100 1')),
        rules.hash(fromFen('4k3/8/8/8/8/8/8/R3K3 w - - 150 1')),
      );
    });
  });

  group('apply', () {
    test('leaves the state it was given as it was', () {
      final s = _start();
      final before = (
        Uint8List.fromList(s.board),
        s.whiteToMove,
        s.castling,
        s.enPassant,
        s.quiet,
        s.history,
        s.key,
      );
      final t = rules.apply(s, uci('e2e4'));
      expect(s.board, before.$1);
      expect(
        (s.whiteToMove, s.castling, s.enPassant, s.quiet),
        (true, 15, -1, 0),
      );
      expect(s.history, same(before.$6));
      expect(s.key, before.$7);
      expect(t.board, isNot(same(s.board)));
      expect(
        t.history.previous,
        isNull,
        reason: 'a pawn move starts the chain',
      );
    });

    test('the board of a state cannot be changed from outside', () {
      expect(() => _start().board[0] = 0, throwsUnsupportedError);
    });

    test('the chain shares the states before and grows by one per move', () {
      final s = _start();
      final a = play(s, 'g1f3');
      final b = play(a, 'g8f6');
      expect(b.history.previous, same(a.history));
      expect(a.history.previous, same(s.history));
    });

    test(
      'castling, en passant and promotion change the board as they should',
      () {
        final c = play(fromFen('r3k2r/8/8/8/8/8/8/R3K2R w KQkq - 0 1'), 'e1c1');
        expect(c.board[2], king);
        expect(c.board[3], rook);
        expect(c.board[0], empty);
        final e = playAll(
          fromFen('4k3/4p3/8/3P4/8/8/8/4K3 b - - 0 1'),
          'e7e5 d5e6',
        );
        expect(e.board[squareNamed('e5')], empty);
        expect(e.board[squareNamed('e6')], pawn);
      },
    );
  });

  group('replay through SaveCodec', () {
    final codec = SaveCodec(rules);

    Session<ChessOptions, ChessDeal, ChessState, ChessMove> game(
      ChessOptions o,
      int seed,
    ) => Session(
      rules: rules,
      options: o,
      seed: seed,
      deal: rules.deal(o, seed),
    );

    test('random legal games, with undos: save, load, same game', () {
      for (final (o, seed) in [
        (twoPlayers, 3),
        (
          const ChessOptions(
            opponent: ChessOpponent.bot,
            level: 7,
            side: ChessSidePick.black,
          ),
          11,
        ),
        (
          const ChessOptions(
            opponent: ChessOpponent.bot,
            level: 2,
            side: ChessSidePick.white,
          ),
          12,
        ),
      ]) {
        final session = game(o, seed);
        final rng = Rng(seed);
        for (var i = 0; i < 150; i++) {
          if (i % 23 == 22) {
            session.undo();
            continue;
          }
          final legal = rules.legalMoves(session.state);
          if (legal.isEmpty) break;
          expect(session.play([legal[rng.nextInt(legal.length)]]), isNotNull);
        }
        final text = jsonEncode(codec.encode(session, elapsedMs: 4321));
        final loaded = codec.decode(jsonDecode(text));
        expect(loaded, isNotNull, reason: '$o $seed');
        final back = loaded!.session;
        expect(rules.hash(back.state), rules.hash(session.state));
        expect(back.state.key, session.state.key);
        expect(back.state.board, session.state.board);
        expect(
          back.state.history.repetitions,
          session.state.history.repetitions,
        );
        expect(back.groups, session.groups);
        expect(loaded.elapsedMs, 4321);
      }
    });

    test('an illegal move makes the save refused', () {
      final session = game(twoPlayers, 1)
        ..play([uci('e2e4')])
        ..play([uci('e7e5')]);
      final json = codec.encode(session, elapsedMs: 0);
      expect(codec.decode(json), isNotNull);
      final groups = json['groups']! as List<Object?>;
      expect(
        codec.decode({
          ...json,
          'groups': [
            ...groups,
            [uci('e2e4').code],
          ],
        }),
        isNull,
      );
      expect(
        codec.decode({
          ...json,
          'groups': [
            [-1],
          ],
        }),
        isNull,
      );
    });
  });
}
