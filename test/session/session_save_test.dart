import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plainsimplegames/platform/storage.dart';
import 'package:plainsimplegames/session/session_controller.dart';
import 'package:plainsimplegames_core/engine/rules.dart';
import 'package:plainsimplegames_core/engine/save_codec.dart';
import 'package:plainsimplegames_core/engine/session.dart';
import 'package:plainsimplegames_core/games/klondike/deal.dart';
import 'package:plainsimplegames_core/games/klondike/move.dart';
import 'package:plainsimplegames_core/games/klondike/options.dart';
import 'package:plainsimplegames_core/games/klondike/rules.dart';
import 'package:plainsimplegames_core/games/klondike/state.dart';

import 'three_moves.dart';

typedef _Klondike =
    SessionController<
      KlondikeOptions,
      KlondikeDeal,
      KlondikeState,
      KlondikeMove
    >;

typedef _KlondikeSession =
    Session<KlondikeOptions, KlondikeDeal, KlondikeState, KlondikeMove>;

const _rules = KlondikeRules();
const _draw = KlondikeMove.draw();
const _save = 'saves/klondike.json';

late Directory _dir;
late AppStorage _storage;

/// Loads the Klondike game from the test folder; new games are dealt from [seeds], in order.
/// Its clock reads a "now" that never moves, so no play time passes in these tests.
Future<_Klondike> _load([List<int> seeds = const [4711, 42]]) {
  final next = seeds.iterator;
  return SessionController.load(
    _rules,
    _storage,
    newSeed: (_, _) => (next..moveNext()).current,
    nowMs: () => 0,
  );
}

/// The Klondike save on disk once every save requested so far has landed: the read waits for
/// them. Fails the test if the file is missing or does not load.
Future<({_KlondikeSession session, int elapsedMs})> _saved() async {
  final saved = SaveCodec(_rules).decode(await _storage.readJson(_save));
  expect(saved, isNotNull, reason: 'a save that loads');
  return saved!;
}

/// A deal-4711 game with [groups] played, as it would be saved.
_KlondikeSession _game(List<List<KlondikeMove>> groups) {
  final options = _rules.defaultOptions;
  final session = Session(
    rules: _rules,
    options: options,
    seed: 4711,
    deal: _rules.deal(options, 4711),
  );
  for (final group in groups) {
    expect(session.play(group), isNotNull);
  }
  return session;
}

/// Sends the app to the background and back, as the engine reports it.
Future<void> _hideAndShow() async {
  Future<void> send(AppLifecycleState state) =>
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .handlePlatformMessage(
            'flutter/lifecycle',
            const StringCodec().encodeMessage(state.toString()),
            (_) {},
          );
  await send(AppLifecycleState.hidden);
  await send(AppLifecycleState.resumed);
}

/// Makes every save of Klondike fail, until the returned function is called: a folder where
/// the temporary file goes cannot be written as a file.
void Function() _blockSaves() {
  final blocker = Directory('${_dir.path}/$_save.tmp')
    ..createSync(recursive: true);
  return () => blocker.deleteSync();
}

/// The errors given to Flutter's error reporting during the test.
List<FlutterErrorDetails> _reportedErrors() {
  final errors = <FlutterErrorDetails>[];
  final previous = FlutterError.onError;
  FlutterError.onError = errors.add;
  addTearDown(() => FlutterError.onError = previous);
  return errors;
}

void main() {
  // The controller follows the app lifecycle through the widgets binding.
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    _dir = Directory.systemTemp.createTempSync('session_save_test');
    _storage = AppStorage(_dir);
  });

  tearDown(() => _dir.deleteSync(recursive: true));

  group('load', () {
    test(
      'without a save, deals a new game and saves it before its first move',
      () async {
        final c = await _load();
        addTearDown(c.dispose);
        expect((c.seed, c.started, c.canUndo), (4711, false, false));
        final saved = await _saved();
        expect((saved.session.seed, saved.session.started), (4711, false));
        expect(saved.elapsedMs, 0);

        // Saved, so leaving the fresh game and coming back keeps its cards.
        final again = await _load([42]);
        addTearDown(again.dispose);
        expect((again.seed, again.started), (4711, false));
      },
    );

    test('resumes a saved game where it was left, and undo works', () async {
      final game = _game([
        [_draw],
        [_draw, _draw],
      ]);
      await _storage.writeJson(
        _save,
        SaveCodec(_rules).encode(game, elapsedMs: 84210),
      );

      final c = await _load();
      addTearDown(c.dispose);
      expect((c.seed, c.started, c.outcome), (4711, true, Outcome.playing));
      expect(_rules.hash(c.state), _rules.hash(game.state));
      expect(c.canUndo, isTrue);

      expect(c.undo(), isTrue);
      expect(
        _rules.hash(c.state),
        _rules.hash(
          _game([
            [_draw],
          ]).state,
        ),
      );
      final saved = await _saved();
      expect(saved.session.groups, [
        [_draw],
      ]);
      expect(saved.elapsedMs, 84210, reason: 'carried through unchanged');

      c.newGame();
      expect((await _saved()).elapsedMs, 0, reason: 'a new game starts at 0');
    });

    test(
      'a broken file counts as no file: a new game is saved over it',
      () async {
        File('${_dir.path}/$_save')
          ..createSync(recursive: true)
          ..writeAsStringSync('{"format": 1, "game": "klon');
        final c = await _load();
        addTearDown(c.dispose);
        expect((c.seed, c.started), (4711, false));
        expect((await _saved()).session.seed, 4711);
      },
    );

    test(
      'drops a finished save: a new game is dealt and saved over it',
      () async {
        const rules = ThreeMoves();
        final won = Session(rules: rules, options: 0, seed: 5, deal: 5)
          ..play([1, 1, 1]);
        expect(rules.outcome(won.state), Outcome.won);
        await _storage.writeJson(
          'saves/three.json',
          const SaveCodec(rules).encode(won, elapsedMs: 9000),
        );

        final c = await SessionController.load(
          rules,
          _storage,
          newSeed: (_, _) => 6,
        );
        addTearDown(c.dispose);
        expect((c.seed, c.state, c.started), (6, 0, false));
        final saved = const SaveCodec(rules)
            .decode(await _storage.readJson('saves/three.json'));
        expect((saved?.session.seed, saved?.elapsedMs), (6, 0));
      },
    );
  });

  group('saving', () {
    test('every play, undo and new game is saved at once', () async {
      final c = await _load();
      addTearDown(c.dispose);

      c.play([_draw]);
      expect((await _saved()).session.groups, hasLength(1));
      c.play([_draw, _draw]);
      expect((await _saved()).session.groups, hasLength(2));
      c.undo();
      expect((await _saved()).session.groups, hasLength(1));
      c.undo();
      final undone = (await _saved()).session;
      expect((undone.groups.length, undone.started), (0, true));
      c.newGame();
      final fresh = (await _saved()).session;
      expect((fresh.seed, fresh.started, fresh.groups.length), (42, false, 0));
    });

    test('a refused action writes nothing', () async {
      final c = await _load();
      addTearDown(c.dispose);
      await _storage.delete(_save);
      expect(c.play([const KlondikeMove.recycle()]), isNull);
      expect(c.undo(), isFalse);
      expect(await _storage.readJson(_save), isNull);
    });

    test(
      'a won game is saved as won, and the next new game is saved',
      () async {
        final seeds = [5, 6].iterator;
        final c = await SessionController.load(
          const ThreeMoves(),
          _storage,
          newSeed: (_, _) => (seeds..moveNext()).current,
        );
        addTearDown(c.dispose);
        c
          ..play([1])
          ..play([1, 1]);
        expect(c.outcome, Outcome.won);
        Future<int?> savedState() async =>
            const SaveCodec(ThreeMoves())
                .decode(await _storage.readJson('saves/three.json'))
                ?.session
                .state;
        expect(await savedState(), 3);

        await _hideAndShow();
        expect(
          await savedState(),
          3,
          reason: 'hiding the app does not bring the game before the win back',
        );

        c.newGame();
        expect(
          await _storage.readJson('saves/three.json'),
          containsPair('seed', 6),
        );
      },
    );

    test('each new deal is picked knowing the deal before it', () async {
      final asked = <int?>[];
      final seeds = [5, 6, 7].iterator;
      int newSeed(int options, int? previous) {
        asked.add(previous);
        return (seeds..moveNext()).current;
      }

      final first = await SessionController.load(
        const ThreeMoves(),
        _storage,
        newSeed: newSeed,
      );
      first
        ..play([1])
        ..play([1, 1]);
      expect(first.outcome, Outcome.won);
      first.dispose();
      await _storage.readJson('saves/three.json');

      // The won game's save is dropped on load, but its deal number still leads to the next.
      final second = await SessionController.load(
        const ThreeMoves(),
        _storage,
        newSeed: newSeed,
      );
      addTearDown(second.dispose);
      second.newGame();
      expect(asked, [null, 5, 6]);
    });

    test(
      'hiding the app writes nothing when the last save got through',
      () async {
        final c = await _load();
        addTearDown(c.dispose);
        c.play([_draw]);
        await _saved();
        File('${_dir.path}/$_save').deleteSync();

        await _hideAndShow();
        expect(await _storage.readJson(_save), isNull);
      },
    );

    test(
      'a failed save is reported, and hiding the app writes it again',
      () async {
        final c = await _load();
        addTearDown(c.dispose);
        await _saved();
        final errors = _reportedErrors();
        final unblock = _blockSaves();

        c.play([_draw]);
        expect((await _saved()).session.groups, isEmpty);
        expect(errors, hasLength(1));
        expect(errors.single.exception, isA<FileSystemException>());

        unblock();
        await _hideAndShow();
        expect((await _saved()).session.groups, hasLength(1));
        expect(errors, hasLength(1));
      },
    );

    test('reopening at once reads the save the closed game queued', () async {
      final first = await _load();
      first
        ..play([_draw])
        ..dispose();
      // No wait in between: the read is ordered after the queued write.
      final c = await _load();
      addTearDown(c.dispose);
      expect((c.seed, c.canUndo), (4711, true));
    });

    test('disposing while a save is pending throws nothing, and stops the hide save', () async {
      final c = await _load();
      await _saved();
      final errors = _reportedErrors();
      final unblock = _blockSaves();

      c.play([_draw]);
      c.dispose();
      expect((await _saved()).session.groups, isEmpty);
      expect(errors, hasLength(1), reason: 'reported, not thrown');

      unblock();
      await _hideAndShow();
      expect((await _saved()).session.groups, isEmpty);
    });

    test('a controller made by the constructor saves nothing', () async {
      final c = SessionController(_rules, newSeed: (_, _) => 4711);
      addTearDown(c.dispose);
      c.play([_draw]);
      await _hideAndShow();
      expect(Directory('${_dir.path}/saves').existsSync(), isFalse);
    });
  });
}
