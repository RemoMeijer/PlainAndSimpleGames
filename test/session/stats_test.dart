import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plainsimplegames/platform/storage.dart';
import 'package:plainsimplegames/session/stats.dart';
import 'package:plainsimplegames_core/engine/rules.dart';

import 'unreadable.dart';

void main() {
  late Directory dir;
  late AppStorage storage;

  setUp(() {
    dir = Directory.systemTemp.createTempSync('stats_test');
    storage = AppStorage(dir);
  });

  tearDown(() => dir.deleteSync(recursive: true));

  File file() => File('${dir.path}/stats.json');

  test('without a file, the stats are empty and nothing is written', () async {
    final stats = await StatsController.load(storage);
    expect(stats.stats.of('klondike', 'draw1'), (
      played: 0,
      won: 0,
      drawn: 0,
      bestMs: null,
    ));
    expect(file().existsSync(), isFalse);
  });

  test('a recorded game is saved, and the next start reads it back', () async {
    final stats = await StatsController.load(storage)
      ..record('klondike', 'draw1', result: Outcome.won, timeMs: 84210)
      ..record('klondike', 'draw1', result: Outcome.lost)
      ..record('klondike', 'draw3', result: Outcome.lost);
    expect(stats.stats.of('klondike', 'draw1'), (
      played: 2,
      won: 1,
      drawn: 0,
      bestMs: 84210,
    ));

    // The read waits for the queued write.
    final again = await StatsController.load(storage);
    expect(again.stats.toJson(), stats.stats.toJson());
    expect(again.stats.of('klondike', 'draw3'), (
      played: 1,
      won: 0,
      drawn: 0,
      bestMs: null,
    ));
  });

  test('clearing a game is saved, and the next start reads it back', () async {
    final stats = await StatsController.load(storage)
      ..record('klondike', 'draw1', result: Outcome.won, timeMs: 84210)
      ..record('mines', 'beginner', result: Outcome.lost)
      ..clear('klondike');
    expect(stats.stats.of('klondike', 'draw1').played, 0);

    final again = await StatsController.load(storage);
    expect(again.stats.toJson(), {
      'mines': {
        'beginner': {'played': 1, 'won': 0},
      },
    });
  });

  for (final (what, text) in [
    ('broken JSON', '{"klondike": {"dr'),
    ('a list', '[1, 2]'),
    ('a string', '"stats"'),
  ]) {
    test('a file of $what counts as no file and is written over', () async {
      file().writeAsStringSync(text);
      final stats = await StatsController.load(storage);
      expect(stats.stats.toJson(), isEmpty);

      stats.record('klondike', 'draw1', result: Outcome.lost);
      final again = await StatsController.load(storage);
      expect(again.stats.of('klondike', 'draw1').played, 1);
    });
  }

  test('a file that cannot be read gives empty stats, is reported and never written over', () async {
    const text = '{"klondike": {"draw1": {"played": 3, "won": 1}}}';
    file().writeAsStringSync(text);
    final errors = reportedErrors();
    final stats = await withUnreadable(
      'stats.json',
      () => StatsController.load(storage),
    );
    expect(stats.stats.toJson(), isEmpty);
    expect(errors, hasLength(1));
    expect(errors.single.exception, isA<FileSystemException>());

    stats.record('klondike', 'draw1', result: Outcome.won, timeMs: 9000);
    expect(stats.stats.of('klondike', 'draw1').played, 1);
    // The read waits for any write the record queued.
    await storage.readJson('stats.json');
    expect(file().readAsStringSync(), text);
  });

  test('a broken entry is dropped and the sound ones are kept', () async {
    file().writeAsStringSync(
      '{"klondike": {"draw1": {"played": 3, "won": 1, "bestMs": 9000},'
      ' "draw3": {"played": 1, "won": 2}}}',
    );
    final stats = await StatsController.load(storage);
    expect(stats.stats.toJson(), {
      'klondike': {
        'draw1': {'played': 3, 'won': 1, 'bestMs': 9000},
      },
    });
  });

  test('a failed write is reported, not thrown', () async {
    final errors = <FlutterErrorDetails>[];
    final previous = FlutterError.onError;
    FlutterError.onError = errors.add;
    addTearDown(() => FlutterError.onError = previous);
    // A folder where the temporary file goes cannot be written as a file.
    Directory('${dir.path}/stats.json.tmp').createSync();

    final stats = await StatsController.load(storage)
      ..record('klondike', 'draw1', result: Outcome.lost);
    expect(stats.stats.of('klondike', 'draw1').played, 1);
    await storage.readJson('stats.json');
    expect(errors, hasLength(1));
    expect(errors.single.exception, isA<FileSystemException>());
  });
}
