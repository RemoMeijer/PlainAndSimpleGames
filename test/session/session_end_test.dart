import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:plainsimplegames/platform/storage.dart';
import 'package:plainsimplegames/session/session_controller.dart';
import 'package:plainsimplegames/session/stats.dart';
import 'package:plainsimplegames_core/engine/rules.dart';
import 'package:plainsimplegames_core/engine/save_codec.dart';
import 'package:plainsimplegames_core/engine/session.dart';

import 'three_moves.dart';
import 'unreadable.dart';

const _rules = ThreeMoves();
const _save = 'saves/three.json';

/// The app killed right after the stats were written: every write or delete requested after
/// that one never happens. [AppStorage] runs them in request order, so this is the disk as a
/// kill at that moment leaves it.
final class _KilledAfterStats extends AppStorage {
  _KilledAfterStats(super.directory);

  bool _killed = false;

  @override
  Future<void> writeJson(String name, Object? value) {
    if (_killed) return Future.value();
    final done = super.writeJson(name, value);
    _killed = name == 'stats.json';
    return done;
  }

  @override
  Future<void> delete(String name) =>
      _killed ? Future.value() : super.delete(name);
}

/// Waits until the save has landed and the stats write the result asks for once it has, then
/// until that one has landed too: each read waits for the writes requested before it.
Future<void> _settled(AppStorage storage) async {
  await storage.readJson(_save);
  await storage.readJson('stats.json');
}

void main() {
  // The controller follows the app lifecycle through the widgets binding.
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory dir;

  setUp(() => dir = Directory.systemTemp.createTempSync('session_end_test'));
  tearDown(() => dir.deleteSync(recursive: true));

  /// The app started again on the folder: its stats, and the game it reopens, dealt from [seed]
  /// if it is a new one.
  Future<(StatsController, SessionController<int, int, int, int>)> restart(
    int seed, {
    ThreeMoves rules = _rules,
  }) async {
    final storage = AppStorage(dir);
    final stats = await StatsController.load(storage);
    final game = await SessionController.load(
      rules,
      storage,
      nowMs: () => 0,
      newSeed: (_, _) => seed,
      stats: stats,
    );
    addTearDown(game.dispose);
    // Let the new game's save land before the test looks at the disk.
    await storage.readJson(_save);
    return (stats, game);
  }

  test('clearing the stats forgets this game\'s results; the game on screen still counts', () async {
    final storage = AppStorage(dir);
    final stats = await StatsController.load(storage);
    final seeds = [5, 6].iterator;
    final game = await SessionController.load(
      _rules,
      storage,
      nowMs: () => 0,
      newSeed: (_, _) => (seeds..moveNext()).current,
      stats: stats,
    );
    addTearDown(game.dispose);
    game
      ..play([1])
      ..play([1, 1]);
    // A result is recorded once the save that ends the game has landed.
    await _settled(storage);
    expect(stats.stats.of('three', 'all').won, 1);
    stats.record('other', 'all', result: Outcome.lost);

    game
      ..newGame()
      ..play([1])
      ..clearStats();
    expect(stats.stats.of('three', 'all').played, 0);
    expect(
      stats.stats.of('other', 'all').played,
      1,
      reason: 'other games keep theirs',
    );
    expect(
      (game.state, game.started),
      (1, true),
      reason: 'the game is untouched',
    );

    game.play([1, 1]);
    await _settled(storage);
    expect(stats.stats.of('three', 'all'), (
      played: 1,
      won: 1,
      drawn: 0,
      bestMs: 0,
    ));
  });

  test(
    'a win is counted once, even when the app is killed right after it',
    () async {
      final storage = _KilledAfterStats(dir);
      final stats = await StatsController.load(storage);
      final c = await SessionController.load(
        _rules,
        storage,
        nowMs: () => 0,
        newSeed: (_, _) => 5,
        stats: stats,
      );
      c
        ..play([1])
        ..play([1, 1]);
      expect(c.outcome, Outcome.won);
      c.dispose();
      await _settled(storage);
      expect(storage._killed, isTrue, reason: 'the win was recorded');

      final (again, game) = await restart(6);
      expect(again.stats.of('three', 'all'), (
        played: 1,
        won: 1,
        drawn: 0,
        bestMs: 0,
      ));
      // Not the game one move before the win, which could be won and counted again.
      expect((game.seed, game.state, game.started), (6, 0, false));
    },
  );

  test('an abandoned game is counted once, even when the app is killed right after it', () async {
    final storage = _KilledAfterStats(dir);
    final stats = await StatsController.load(storage);
    final seeds = [5, 6].iterator;
    final c = await SessionController.load(
      _rules,
      storage,
      nowMs: () => 0,
      newSeed: (_, _) => (seeds..moveNext()).current,
      stats: stats,
    );
    c
      ..play([1])
      ..newGame();
    c.dispose();
    await _settled(storage);
    expect(storage._killed, isTrue, reason: 'the loss was recorded');

    final (again, game) = await restart(7);
    expect(again.stats.of('three', 'all'), (
      played: 1,
      won: 0,
      drawn: 0,
      bestMs: null,
    ));
    // The new game, not the abandoned one, which could be abandoned and counted again.
    expect((game.seed, game.started), (6, false));
  });

  test(
    'a won game is saved as won, and reopening it records nothing',
    () async {
      final storage = AppStorage(dir);
      final stats = await StatsController.load(storage);
      final c = await SessionController.load(
        _rules,
        storage,
        nowMs: () => 0,
        newSeed: (_, _) => 5,
        stats: stats,
      );
      c.play([1, 1, 1]);
      c.dispose();
      await _settled(storage);
      final saved = const SaveCodec(_rules)
          .decode(await storage.readJson(_save));
      expect(saved?.session.state, 3);

      final (again, game) = await restart(6);
      expect(again.stats.of('three', 'all').played, 1);
      expect((game.seed, game.state), (6, 0));
    },
  );

  test('a save that cannot be read is not written over', () async {
    final storage = AppStorage(dir);
    final game = Session(rules: _rules, options: 0, seed: 5, deal: 5)
      ..play([1]);
    await storage.writeJson(
      _save,
      const SaveCodec(_rules).encode(game, elapsedMs: 700),
    );
    final file = File('${dir.path}/$_save');
    final before = file.readAsStringSync();

    await withUnreadable(
      'three.json',
      () => expectLater(
        SessionController.load(
          _rules,
          storage,
          nowMs: () => 0,
          newSeed: (_, _) => 6,
        ),
        throwsA(isA<FileSystemException>()),
      ),
    );
    // Waits for any write the load might have queued, then compares the file byte for byte.
    await storage.readJson(_save);
    expect(file.readAsStringSync(), before);
    expect(
      const SaveCodec(_rules).decode(await storage.readJson(_save))?.elapsedMs,
      700,
      reason: 'still the game in progress',
    );
  });

  test(
    'a failed save records nothing, and the game comes back on reopen',
    () async {
      final storage = AppStorage(dir);
      final stats = await StatsController.load(storage);
      final c = await SessionController.load(
        _rules,
        storage,
        nowMs: () => 0,
        newSeed: (_, _) => 5,
        stats: stats,
      );
      c.play([1, 1]);
      await storage.readJson(_save);
      final errors = reportedErrors();
      // A folder where the temporary file goes: the winning save fails.
      final blocker = Directory('${dir.path}/$_save.tmp')..createSync();
      c.play([1]);
      expect(c.outcome, Outcome.won);
      await _settled(storage);
      expect(errors, hasLength(1), reason: 'the failed save is reported');
      expect(stats.stats.toJson(), isEmpty);
      expect(File('${dir.path}/stats.json').existsSync(), isFalse);

      // Killed now: the disk still holds the game before the win, which may be won again,
      // and is then counted once.
      blocker.deleteSync();
      final (again, game) = await restart(6);
      expect((game.seed, game.state, game.started), (5, 2, true));
      game.play([1]);
      // Recorded once the win's save has landed, through the reopened app's own storage.
      for (var i = 0; i < 1000 && again.stats.toJson().isEmpty; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 1));
      }
      expect(again.stats.of('three', 'all'), (
        played: 1,
        won: 1,
        drawn: 0,
        bestMs: 0,
      ));
    },
  );

  test('a draw is counted once, as played and drawn, not lost', () async {
    const draws = ThreeMoves(end: Outcome.drawn);
    final storage = AppStorage(dir);
    final stats = await StatsController.load(storage);
    final c = await SessionController.load(
      draws,
      storage,
      nowMs: () => 0,
      newSeed: (_, _) => 5,
      stats: stats,
    );
    c
      ..play([1])
      ..play([1, 1]);
    expect(c.outcome, Outcome.drawn);
    expect(c.play([1]), isNull, reason: 'a drawn game is over');
    c.dispose();
    await _settled(storage);
    expect(stats.stats.of('three', 'all'), (
      played: 1,
      won: 0,
      drawn: 1,
      bestMs: null,
    ));

    // Reopened, the drawn game is dropped without being counted again.
    final (again, game) = await restart(6, rules: draws);
    expect(again.stats.of('three', 'all').played, 1);
    expect((game.seed, game.started), (6, false));
  });

  group('a game whose stats key is null is not counted', () {
    const uncounted = ThreeMoves(key: null);

    Future<(AppStorage, StatsController, SessionController<int, int, int, int>)>
    open() async {
      final storage = AppStorage(dir);
      final stats = await StatsController.load(storage);
      final seeds = [5, 6].iterator;
      final game = await SessionController.load(
        uncounted,
        storage,
        nowMs: () => 0,
        newSeed: (_, _) => (seeds..moveNext()).current,
        stats: stats,
      );
      addTearDown(game.dispose);
      return (storage, stats, game);
    }

    test('when it ends', () async {
      final (storage, stats, game) = await open();
      game.play([1, 1, 1]);
      expect(game.outcome, Outcome.won);
      await _settled(storage);
      expect(stats.stats.toJson(), isEmpty);
      expect(File('${dir.path}/stats.json').existsSync(), isFalse);
    });

    test('when it is abandoned', () async {
      final (storage, stats, game) = await open();
      game
        ..play([1])
        ..newGame();
      expect((game.seed, game.started), (6, false));
      await _settled(storage);
      expect(stats.stats.toJson(), isEmpty);
      expect(File('${dir.path}/stats.json').existsSync(), isFalse);
    });
  });

  for (final (what, bytes) in [
    ('missing', null),
    ('not JSON', '{"format": 1, "ga'.codeUnits),
    ('not UTF-8', [0x7b, 0xff, 0xfe, 0x7d]),
  ]) {
    test('a save that is $what gives a new deal, saved at once', () async {
      if (bytes != null) {
        File('${dir.path}/$_save')
          ..createSync(recursive: true)
          ..writeAsBytesSync(bytes);
      }
      final (_, game) = await restart(6);
      expect((game.seed, game.started), (6, false));
      final saved = const SaveCodec(_rules)
          .decode(await AppStorage(dir).readJson(_save));
      expect(saved?.session.seed, 6);
    });
  }
}
