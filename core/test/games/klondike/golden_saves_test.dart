import 'dart:convert';
import 'dart:io';

import 'package:plainsimplegames_core/engine/rules.dart';
import 'package:plainsimplegames_core/engine/save_codec.dart';
import 'package:plainsimplegames_core/games/klondike/options.dart';
import 'package:test/test.dart';

import 'fixtures.dart';

typedef _Golden = ({
  String file,
  DrawCount draw,
  int seed,
  int elapsedMs,
  int hash,
  int moves,
  int groups,
  int recycles,
  int fan,
  List<int> down,
  List<int> pileSizes,
  Outcome outcome,
});

/// Saves written once with the real `SaveCodec` and never edited (the near-won one is
/// `near_won_save_test.dart`). Each fact below was read off the game when the file was made.
const List<_Golden> _goldens = [
  (
    file: 'draw1_mid_game_save',
    draw: DrawCount.one,
    seed: 12345,
    elapsedMs: 312000,
    hash: 3782746224,
    moves: 60,
    groups: 60,
    recycles: 1,
    fan: 1,
    down: [0, 1, 2, 2, 3, 5, 6],
    pileSizes: [3, 16, 0, 0, 0, 0, 4, 3, 6, 3, 4, 6, 7],
    outcome: Outcome.playing,
  ),
  (
    file: 'draw3_recycles_save',
    draw: DrawCount.three,
    seed: 987,
    elapsedMs: 845000,
    hash: 3598874710,
    moves: 35,
    groups: 35,
    recycles: 3,
    fan: 0,
    down: [0, 1, 0, 3, 4, 5, 6],
    pileSizes: [20, 0, 2, 1, 0, 0, 3, 2, 1, 5, 5, 6, 7],
    outcome: Outcome.playing,
  ),
  // The near-won save plus its last move. The app drops a finished save on load.
  (
    file: 'won_save',
    draw: DrawCount.one,
    seed: 0,
    elapsedMs: 760000,
    hash: 742468120,
    moves: 76,
    groups: 52,
    recycles: 0,
    fan: 0,
    down: [0, 0, 0, 0, 0, 0, 0],
    pileSizes: [0, 0, 13, 13, 13, 13, 0, 0, 0, 0, 0, 0, 0],
    outcome: Outcome.won,
  ),
];

void main() {
  final codec = SaveCodec(rules);

  for (final g in _goldens) {
    group('golden ${g.file}', () {
      final json = jsonDecode(
        File('test/golden/klondike/${g.file}.json').readAsStringSync(),
      );

      test('loads, and its replay reaches the recorded hash', () {
        expect(json['hash'], g.hash, reason: frozenSaveFailure);
        final loaded = codec.decode(json);
        expect(loaded, isNotNull, reason: frozenSaveFailure);
        expect(
          rules.hash(loaded!.session.state),
          g.hash,
          reason: frozenSaveFailure,
        );
        expect(loaded.elapsedMs, g.elapsedMs, reason: frozenSaveFailure);
        expect(loaded.session.seed, g.seed, reason: frozenSaveFailure);
        expect(loaded.session.options.draw, g.draw, reason: frozenSaveFailure);
      });

      test('has the state it was saved with', () {
        final loaded = codec.decode(json);
        expect(loaded, isNotNull, reason: frozenSaveFailure);
        final s = loaded!.session.state;
        expect(s.moves, g.moves, reason: frozenSaveFailure);
        expect(
          loaded.session.groups.length,
          g.groups,
          reason: frozenSaveFailure,
        );
        expect(s.recycles, g.recycles, reason: frozenSaveFailure);
        expect(s.fan, g.fan, reason: frozenSaveFailure);
        expect(s.down, g.down, reason: frozenSaveFailure);
        expect(
          [for (final p in s.piles) p.length],
          g.pileSizes,
          reason: frozenSaveFailure,
        );
        expect(rules.outcome(s), g.outcome, reason: frozenSaveFailure);
      });

      test('re-saving the loaded game gives the same JSON', () {
        final loaded = codec.decode(json)!;
        expect(
          codec.encode(loaded.session, elapsedMs: loaded.elapsedMs),
          json,
          reason: frozenSaveFailure,
        );
      });
    });
  }
}
