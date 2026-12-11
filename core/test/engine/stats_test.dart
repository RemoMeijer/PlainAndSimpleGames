import 'dart:convert';

import 'package:plainsimplegames_core/engine/rules.dart';
import 'package:plainsimplegames_core/engine/stats.dart';
import 'package:test/test.dart';

const StatsEntry _zero = (played: 0, won: 0, drawn: 0, bestMs: null);

void main() {
  test('nothing recorded reads as zero', () {
    expect(const Stats().of('klondike', 'draw1'), _zero);
    expect(const Stats().toJson(), isEmpty);
  });

  test('a win counts as played and won, with its time as the best', () {
    final stats = const Stats().record(
      'klondike',
      'draw1',
      result: Outcome.won,
      timeMs: 90000,
    );
    expect(stats.of('klondike', 'draw1'), (
      played: 1,
      won: 1,
      drawn: 0,
      bestMs: 90000,
    ));
  });

  test('a loss or an abandoned game counts as played only, without a time', () {
    final stats = const Stats().record(
      'klondike',
      'draw1',
      result: Outcome.lost,
      timeMs: 1000,
    );
    expect(stats.of('klondike', 'draw1'), (
      played: 1,
      won: 0,
      drawn: 0,
      bestMs: null,
    ));
  });

  test('the best time is the fastest win; losses and slower wins keep it', () {
    final stats = const Stats()
        .record('klondike', 'draw1', result: Outcome.won, timeMs: 90000)
        .record('klondike', 'draw1', result: Outcome.won, timeMs: 60000)
        .record('klondike', 'draw1', result: Outcome.won, timeMs: 70000)
        .record('klondike', 'draw1', result: Outcome.lost, timeMs: 10)
        .record('klondike', 'draw1', result: Outcome.won);
    expect(stats.of('klondike', 'draw1'), (
      played: 5,
      won: 4,
      drawn: 0,
      bestMs: 60000,
    ));
  });

  test('a draw counts as played and drawn, without a time', () {
    final stats = const Stats()
        .record('chess', 'level3', result: Outcome.won, timeMs: 90000)
        .record('chess', 'level3', result: Outcome.drawn, timeMs: 1000)
        .record('chess', 'level3', result: Outcome.drawn)
        .record('chess', 'level3', result: Outcome.lost);
    expect(stats.of('chess', 'level3'), (
      played: 4,
      won: 1,
      drawn: 2,
      bestMs: 90000,
    ));
  });

  test('a game still being played has no result to record', () {
    expect(
      () => const Stats().record('chess', 'level3', result: Outcome.playing),
      throwsArgumentError,
    );
  });

  test('a win without a time keeps no best time', () {
    final stats = const Stats().record('mines', 'custom', result: Outcome.won);
    expect(stats.of('mines', 'custom'), (
      played: 1,
      won: 1,
      drawn: 0,
      bestMs: null,
    ));
  });

  test('games and stats keys are counted separately', () {
    final stats = const Stats()
        .record('klondike', 'draw1', result: Outcome.won, timeMs: 5)
        .record('klondike', 'draw3', result: Outcome.lost)
        .record('klondike', 'draw3', result: Outcome.lost)
        .record('mines', 'draw1', result: Outcome.lost);
    expect(stats.of('klondike', 'draw1'), (
      played: 1,
      won: 1,
      drawn: 0,
      bestMs: 5,
    ));
    expect(stats.of('klondike', 'draw3'), (
      played: 2,
      won: 0,
      drawn: 0,
      bestMs: null,
    ));
    expect(stats.of('mines', 'draw1'), (
      played: 1,
      won: 0,
      drawn: 0,
      bestMs: null,
    ));
    expect(stats.of('mines', 'beginner'), _zero);
  });

  test('clear forgets one game under every key, and leaves the others', () {
    final before = const Stats()
        .record('klondike', 'draw1', result: Outcome.won, timeMs: 5)
        .record('klondike', 'draw3', result: Outcome.lost)
        .record('mines', 'beginner', result: Outcome.lost);
    final after = before.clear('klondike');
    expect(after.of('klondike', 'draw1'), _zero);
    expect(after.of('klondike', 'draw3'), _zero);
    expect(after.of('mines', 'beginner'), (
      played: 1,
      won: 0,
      drawn: 0,
      bestMs: null,
    ));
    expect(after.toJson().keys, ['mines']);
    expect(before.of('klondike', 'draw1'), (
      played: 1,
      won: 1,
      drawn: 0,
      bestMs: 5,
    ));
  });

  test('record returns new stats and leaves the old ones as they were', () {
    final one = const Stats().record(
      'klondike',
      'draw1',
      result: Outcome.won,
      timeMs: 9,
    );
    final two = one.record('klondike', 'draw1', result: Outcome.lost);
    expect(one.of('klondike', 'draw1'), (
      played: 1,
      won: 1,
      drawn: 0,
      bestMs: 9,
    ));
    expect(two.of('klondike', 'draw1'), (
      played: 2,
      won: 1,
      drawn: 0,
      bestMs: 9,
    ));
  });

  test('stats.json has the documented shape', () {
    final stats = const Stats()
        .record('klondike', 'draw1', result: Outcome.won, timeMs: 84210)
        .record('klondike', 'draw3', result: Outcome.lost);
    expect(stats.toJson(), {
      'klondike': {
        'draw1': {'played': 1, 'won': 1, 'bestMs': 84210},
        'draw3': {'played': 1, 'won': 0},
      },
    });
  });

  test('drawn is written only once there is a draw', () {
    final stats = const Stats()
        .record('chess', 'level1', result: Outcome.won, timeMs: 5)
        .record('chess', 'level2', result: Outcome.drawn)
        .record('chess', 'level2', result: Outcome.lost);
    expect(stats.toJson(), {
      'chess': {
        'level1': {'played': 1, 'won': 1, 'bestMs': 5},
        'level2': {'played': 2, 'won': 0, 'drawn': 1},
      },
    });
  });

  test('draws survive a round trip through JSON text', () {
    final stats = const Stats()
        .record('chess', 'level2', result: Outcome.won)
        .record('chess', 'level2', result: Outcome.drawn)
        .record('chess', 'level2', result: Outcome.drawn)
        .record('chess', 'level5', result: Outcome.lost);
    final loaded = Stats.fromJson(jsonDecode(jsonEncode(stats.toJson())));
    expect(loaded.toJson(), stats.toJson());
    expect(loaded.of('chess', 'level2'), (
      played: 3,
      won: 1,
      drawn: 2,
      bestMs: null,
    ));
    expect(
      loaded
          .record('chess', 'level2', result: Outcome.drawn)
          .of('chess', 'level2')
          .drawn,
      3,
    );
  });

  test(
    'a file from before draws reads with none, and is written back as it was',
    () {
      const text =
          '{"klondike": {"draw1": {"played": 12, "won": 5, "bestMs": 84210}}}';
      final stats = Stats.fromJson(jsonDecode(text));
      expect(stats.of('klondike', 'draw1'), (
        played: 12,
        won: 5,
        drawn: 0,
        bestMs: 84210,
      ));
      expect(stats.toJson(), jsonDecode(text));
    },
  );

  test('stats survive a round trip through JSON text', () {
    final stats = const Stats()
        .record('klondike', 'draw1', result: Outcome.won, timeMs: 84210)
        .record('klondike', 'draw1', result: Outcome.lost)
        .record('klondike', 'draw3', result: Outcome.lost)
        .record('mines', 'custom', result: Outcome.won);
    final loaded = Stats.fromJson(jsonDecode(jsonEncode(stats.toJson())));
    expect(loaded.toJson(), stats.toJson());
    expect(loaded.of('klondike', 'draw1'), (
      played: 2,
      won: 1,
      drawn: 0,
      bestMs: 84210,
    ));
    expect(
      loaded
          .record('klondike', 'draw1', result: Outcome.won, timeMs: 1)
          .of('klondike', 'draw1'),
      (played: 3, won: 2, drawn: 0, bestMs: 1),
    );
  });

  group('a broken file counts as no file, entry by entry', () {
    const good = {'played': 3, 'won': 1, 'bestMs': 500};

    for (final json in <Object?>[
      null,
      42,
      'stats',
      <Object?>[good],
      <Object?, Object?>{},
    ]) {
      test('$json gives empty stats', () {
        expect(Stats.fromJson(json).toJson(), isEmpty);
      });
    }

    test('a broken entry is dropped and the sound ones are kept', () {
      final stats = Stats.fromJson(<Object?, Object?>{
        'klondike': <Object?, Object?>{
          'draw1': good,
          'draw3': {'played': 1, 'won': 2},
          7: good,
        },
        'mines': 'oops',
        3: <Object?, Object?>{'beginner': good},
        'other': <Object?, Object?>{'x': null},
      });
      expect(stats.toJson(), {
        'klondike': {'draw1': good},
      });
    });

    for (final (name, entry) in <(String, Object?)>[
      ('not a map', 5),
      ('played missing', {'won': 0}),
      ('won missing', {'played': 0}),
      ('played not an int', {'played': '3', 'won': 0}),
      ('won not an int', {'played': 3, 'won': 1.0}),
      ('played negative', {'played': -1, 'won': 0}),
      ('won negative', {'played': 1, 'won': -1}),
      ('more won than played', {'played': 1, 'won': 2}),
      ('drawn not an int', {'played': 3, 'won': 1, 'drawn': '1'}),
      ('drawn negative', {'played': 3, 'won': 1, 'drawn': -1}),
      ('more won and drawn than played', {'played': 3, 'won': 2, 'drawn': 2}),
      ('drawn without a game', {'played': 0, 'won': 0, 'drawn': 1}),
      ('best time negative', {'played': 1, 'won': 1, 'bestMs': -1}),
      ('best time not an int', {'played': 1, 'won': 1, 'bestMs': '9'}),
      ('best time without a win', {'played': 1, 'won': 0, 'bestMs': 9}),
    ]) {
      test('an entry with $name is dropped', () {
        final stats = Stats.fromJson({
          'klondike': {'draw1': entry},
        });
        expect(stats.of('klondike', 'draw1'), _zero);
      });
    }

    test('keys this version does not know are ignored', () {
      final stats = Stats.fromJson({
        'klondike': {
          'draw1': {'played': 4, 'won': 2, 'streak': 2},
        },
      });
      expect(stats.of('klondike', 'draw1'), (
        played: 4,
        won: 2,
        drawn: 0,
        bestMs: null,
      ));
    });
  });
}
