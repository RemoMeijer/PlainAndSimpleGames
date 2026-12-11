import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plainsimplegames/platform/storage.dart';
import 'package:plainsimplegames/session/session_controller.dart';
import 'package:plainsimplegames/session/stats.dart';
import 'package:plainsimplegames_core/engine/rules.dart';
import 'package:plainsimplegames_core/engine/save_codec.dart';
import 'package:plainsimplegames_core/engine/session.dart';
import 'package:plainsimplegames_core/games/klondike/move.dart';
import 'package:plainsimplegames_core/games/klondike/rules.dart';

import 'three_moves.dart';

const _klondike = KlondikeRules();
const _draw = KlondikeMove.draw();
const _three = ThreeMoves();

late Directory _dir;
late AppStorage _storage;
late StatsController _stats;

/// The monotonic "now" every controller here reads; tests move it by hand.
var _now = 0;

/// Loads the game of [rules] from the test folder, recording into [_stats]; new games are
/// dealt from 1, 2, 3, ...
Future<SessionController<O, D, S, M>> _load<O, D, S, M>(
  Rules<O, D, S, M> rules,
) async {
  var seed = 0;
  final c = await SessionController.load(
    rules,
    _storage,
    newSeed: (_, _) => ++seed,
    stats: _stats,
    nowMs: () => _now,
  );
  addTearDown(c.dispose);
  return c;
}

/// The play time in the save of game [id] once every save requested so far has landed.
Future<int?> _savedMs<O, D, S, M>(Rules<O, D, S, M> rules) async =>
    SaveCodec(rules)
        .decode(await _storage.readJson('saves/${rules.id}.json'))
        ?.elapsedMs;

/// Sends the app to [state], as the engine reports it.
Future<void> _lifecycle(AppLifecycleState state) =>
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .handlePlatformMessage(
          'flutter/lifecycle',
          const StringCodec().encodeMessage(state.toString()),
          (_) {},
        );

void main() {
  // The controller follows the app lifecycle through the widgets binding.
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    _dir = Directory.systemTemp.createTempSync('session_clock_test');
    _storage = AppStorage(_dir);
    _stats = await StatsController.load(_storage);
    _now = 1000;
  });

  tearDown(() => _dir.deleteSync(recursive: true));

  group('the clock', () {
    test(
      'starts at the first move and runs while the game is played',
      () async {
        final c = await _load(_klondike);
        _now = 5000;
        expect(c.elapsedMs, 0, reason: 'a fresh game is not timed');

        c
          ..play([_draw])
          ..play([_draw]);
        _now = 8000;
        expect(c.elapsedMs, 3000);
        c
          ..undo()
          ..undo();
        _now = 9000;
        expect(
          c.elapsedMs,
          4000,
          reason: 'undo keeps the same game, back to its start too',
        );
        expect(c.started, isTrue);
        expect(
          await _savedMs(_klondike),
          3000,
          reason: 'saved with each change',
        );
      },
    );

    test('pauses while the app is hidden, and saves its time then', () async {
      final c = await _load(_klondike);
      c.play([_draw]);
      _now = 3000;
      await _lifecycle(AppLifecycleState.hidden);
      expect(await _savedMs(_klondike), 2000);

      _now = 60000;
      expect(c.elapsedMs, 2000, reason: 'never counts while hidden');
      await _lifecycle(AppLifecycleState.resumed);
      _now = 61000;
      expect(c.elapsedMs, 3000);
    });

    test(
      'a game loaded while the app is hidden does not count until it shows',
      () async {
        addTearDown(() => _lifecycle(AppLifecycleState.resumed));
        await _lifecycle(AppLifecycleState.hidden);
        final c = await _load(_klondike);
        c.play([_draw]);
        _now = 60000;
        expect(c.elapsedMs, 0, reason: 'background time is not play time');

        await _lifecycle(AppLifecycleState.resumed);
        _now = 62000;
        expect(c.elapsedMs, 2000);
      },
    );

    test('stops when the screen goes; a resumed game counts on', () async {
      final first = await SessionController.load(
        _klondike,
        _storage,
        nowMs: () => _now,
      );
      first.play([_draw]);
      _now = 4000;
      first.dispose();
      expect(await _savedMs(_klondike), 3000, reason: 'saved on leaving');

      _now = 100000;
      final c = await _load(_klondike);
      expect((c.started, c.elapsedMs), (true, 3000));
      _now = 102000;
      expect(c.elapsedMs, 5000);
    });

    test('stops when the game is won', () async {
      final c = await _load(_three);
      c.play([1, 1]);
      _now = 4000;
      c.play([1]);
      expect(c.outcome, Outcome.won);
      _now = 9000;
      expect(c.elapsedMs, 3000);
    });

    test('a new game starts at 0 and waits for its first move', () async {
      final c = await _load(_klondike);
      c.play([_draw]);
      _now = 4000;
      c.newGame();
      _now = 6000;
      expect(c.elapsedMs, 0);
      expect(await _savedMs(_klondike), 0);
      c.play([_draw]);
      _now = 6500;
      expect(c.elapsedMs, 500);
    });
  });

  group('stats', () {
    test('a win is recorded once, with its time', () async {
      final c = await _load(_three);
      c.play([1]);
      _now = 2500;
      c.play([1, 1]);
      // Recorded once the save of the won game has landed; the read waits for it.
      await _storage.readJson('saves/three.json');
      expect(_stats.stats.of('three', 'all'), (
        played: 1,
        won: 1,
        drawn: 0,
        bestMs: 1500,
      ));

      c.newGame();
      expect(_stats.stats.of('three', 'all').played, 1, reason: 'final');
      expect((await StatsController.load(_storage)).stats.of('three', 'all'), (
        played: 1,
        won: 1,
        drawn: 0,
        bestMs: 1500,
      ), reason: 'saved in stats.json');
    });

    test('a started game left by New game is recorded as lost', () async {
      final c = await _load(_klondike);
      c
        ..play([_draw])
        ..undo()
        ..newGame();
      // Recorded once the new deal's save has landed; the read waits for it.
      await _storage.readJson('saves/klondike.json');
      expect(_stats.stats.of('klondike', 'draw1'), (
        played: 1,
        won: 0,
        drawn: 0,
        bestMs: null,
      ));
    });

    test('a fresh game dealt again is not counted', () async {
      final c = await _load(_klondike);
      c
        ..newGame()
        ..newGame();
      expect(_stats.stats.toJson(), isEmpty);
    });

    test('a finished save is dropped without counting it again', () async {
      final won = Session(rules: _three, options: 0, seed: 5, deal: 5)
        ..play([1, 1, 1]);
      await _storage.writeJson(
        'saves/three.json',
        const SaveCodec(_three).encode(won, elapsedMs: 9000),
      );
      final c = await _load(_three);
      expect(c.started, isFalse);
      c.newGame();
      expect(_stats.stats.toJson(), isEmpty);
    });
  });
}
