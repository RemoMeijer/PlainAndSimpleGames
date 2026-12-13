import 'dart:convert';
import 'dart:io';

import 'package:plainsimplegames_core/engine/rules.dart';
import 'package:plainsimplegames_core/engine/save_codec.dart';
import 'package:plainsimplegames_core/games/chess/fen.dart';
import 'package:plainsimplegames_core/games/chess/options.dart';
import 'package:plainsimplegames_core/games/chess/rules.dart';
import 'package:test/test.dart';

import 'fixtures.dart';

const _frozen =
    'a frozen save no longer loads or no longer matches: the save format, deal or move '
    'encoding changed. Never edit a golden. If the change is intended, bump rulesVersion, '
    'keep this golden and change its test to expect a clean refusal (or a migration), and '
    'add new goldens for the new version (docs/ARCHITECTURE.md §10)';

/// Saves written once with the real `SaveCodec` and never edited. Each fact below was read off
/// the game when the file was made. The Black game's moves are random legal ones (there was no
/// bot yet): what it freezes is the encoding, the deal with the bot's first move, and the replay.
const _goldens = [
  (
    file: 'bot_black_mid_game_save',
    hash: 2711504331,
    groups: 12,
    human: ChessSide.black,
    fen: 'rnbq1bnr/1ppppk1p/p4p2/6p1/8/3P1PP1/PPPBP2P/RNQ1KBNR b KQ - 4 1',
    outcome: Outcome.playing,
    end: null,
  ),
  (
    file: 'two_players_save',
    hash: 473280261,
    groups: 10,
    human: null,
    fen: 'r1bqkb1r/pppp1ppp/2n5/8/2Bpn3/5N2/PPP2PPP/RNBQ1RK1 w kq - 0 1',
    outcome: Outcome.playing,
    end: null,
  ),
  (
    file: 'draw_by_repetition_save',
    hash: 1296281390,
    groups: 8,
    human: null,
    fen: 'rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 8 1',
    outcome: Outcome.drawn,
    end: ChessEnd.repetition,
  ),
];

void main() {
  final codec = SaveCodec(rules);

  for (final g in _goldens) {
    group('golden ${g.file}', () {
      final json = jsonDecode(
        File('test/golden/chess/${g.file}.json').readAsStringSync(),
      );

      test('loads with the state it was saved with', () {
        final loaded = codec.decode(json);
        expect(loaded, isNotNull, reason: _frozen);
        final s = loaded!.session.state;
        expect(rules.hash(s), g.hash, reason: _frozen);
        expect(fenOf(s.toBoard()), g.fen, reason: _frozen);
        expect(s.human, g.human, reason: _frozen);
        expect(loaded.session.groups.length, g.groups, reason: _frozen);
        expect(rules.outcome(s), g.outcome, reason: _frozen);
        expect(rules.ending(s), g.end, reason: _frozen);
      });

      test('re-saving the loaded game gives the same JSON', () {
        final loaded = codec.decode(json)!;
        expect(
          codec.encode(loaded.session, elapsedMs: loaded.elapsedMs),
          json,
          reason: _frozen,
        );
      });
    });
  }

  test('the Black game starts with the bot\'s first move already played', () {
    final json = jsonDecode(
      File('test/golden/chess/bot_black_mid_game_save.json').readAsStringSync(),
    );
    final loaded = codec.decode(json)!;
    final session = loaded.session;
    expect(session.state.human, ChessSide.black);
    expect(session.startState.whiteToMove, isFalse);
    expect(session.groups.first.single.code, isNot(session.deal.first!.code));
  });

  test('a finished save loads, and nothing more can be played on it', () {
    final json = jsonDecode(
      File('test/golden/chess/draw_by_repetition_save.json').readAsStringSync(),
    );
    final session = codec.decode(json)!.session;
    expect(session.play([uci('g1f3')]), isNull);
    expect(session.canUndo, isFalse);
  });

  test('a save with a changed move, hash or deal is refused', () {
    final json = jsonDecode(
      File('test/golden/chess/two_players_save.json').readAsStringSync(),
    ) as Map<String, Object?>;
    expect(codec.decode(json), isNotNull);
    final groups = (json['groups']! as List<Object?>).cast<List<Object?>>();
    expect(
      codec.decode({
        ...json,
        'groups': [
          [uci('e2e5').code],
          ...groups.skip(1),
        ],
      }),
      isNull,
    );
    expect(codec.decode({...json, 'hash': (json['hash']! as int) ^ 1}), isNull);
    expect(
      codec.decode({
        ...json,
        'deal': {'side': 'white', 'bot': 1},
      }),
      isNull,
    );
    expect(codec.decode({...json, 'rules': 2}), isNull);
  });
}
