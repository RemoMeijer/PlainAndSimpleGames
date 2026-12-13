import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plainsimplegames/platform/storage.dart';
import 'package:plainsimplegames/session/opponent.dart';
import 'package:plainsimplegames/session/session_controller.dart';
import 'package:plainsimplegames/session/stats.dart';
import 'package:plainsimplegames_core/engine/rules.dart';
import 'package:plainsimplegames_core/engine/save_codec.dart';

/// Whether the computer plays (else two players take turns), and how long its search runs, or
/// [_fails] or [_refused].
typedef _Options = ({bool computer, int thinkMs});

/// The moves played so far, and whether the computer plays, copied from the options by `start`
/// as chess copies the player's side.
typedef _State = ({bool computer, int moves});

/// The computer's search throws, as a bug in a game's bot would.
const _fails = -1;

/// The computer's search returns the player's move, which the rules refuse it.
const _refused = -2;

const _quick = (computer: true, thinkMs: 0);
const _slow = (computer: true, thinkMs: 300);

/// Six moves, taking turns: the player first with move 1, then the other side, the computer with
/// move 2 (another player with move 1 again). The sixth move ends the game: the computer's,
/// which the player loses; between two players won, and not counted.
final class _Turns implements Rules<_Options, int, _State, int> {
  const _Turns();

  @override
  String get id => 'turns';
  @override
  int get rulesVersion => 1;
  @override
  _Options get defaultOptions => _quick;
  @override
  Object? encodeOptions(_Options o) => {
    'computer': o.computer,
    'thinkMs': o.thinkMs,
  };
  @override
  _Options decodeOptions(Object? json) => switch (json) {
    {'computer': final bool computer, 'thinkMs': final int thinkMs} => (
      computer: computer,
      thinkMs: thinkMs,
    ),
    _ => throw const FormatException('options'),
  };
  @override
  String? statsKey(_Options o) => o.computer ? 'bot' : null;

  @override
  int deal(_Options o, int seed) => seed;
  @override
  Object? encodeDeal(int d) => d;
  @override
  int decodeDeal(Object? json) =>
      json is int ? json : throw const FormatException('deal');
  @override
  _State start(_Options o, int deal) => (computer: o.computer, moves: 0);

  @override
  int encodeMove(int m) => m;
  @override
  int? decodeMove(int code) => code == 1 || code == 2 ? code : null;
  @override
  bool isLegal(_State s, int m) =>
      s.moves < 6 && m == (_computerToMove(s) ? 2 : 1);
  @override
  _State apply(_State s, int m) => (computer: s.computer, moves: s.moves + 1);
  @override
  Outcome outcome(_State s) => s.moves < 6
      ? Outcome.playing
      : s.computer
      ? Outcome.lost
      : Outcome.won;
  @override
  int hash(_State s) => s.moves * 2 + (s.computer ? 1 : 0);
}

bool _computerToMove(_State s) => s.computer && s.moves.isOdd;

/// The fake opponent's search: busy for the options' time, as a search the isolate can't
/// leave, then its move.
int _computerMove(_Options o, int deal, _State s) {
  if (o.thinkMs == _fails) throw StateError('search broke');
  if (o.thinkMs == _refused) return 1;
  final watch = Stopwatch()..start();
  while (watch.elapsedMilliseconds < o.thinkMs) {}
  return 2;
}

typedef _Controller = SessionController<_Options, int, _State, int>;

/// Counts the saves of the game requested from it.
final class _CountingStorage extends AppStorage {
  _CountingStorage(super.directory);

  int saves = 0;

  @override
  Future<void> writeJson(String name, Object? value) {
    if (name == 'saves/turns.json') saves++;
    return super.writeJson(name, value);
  }
}

late Directory _dir;
late _CountingStorage _storage;
late StatsController _stats;

/// Loads the game from the test folder, new games dealt with [options]; the computer waits
/// [pace] and notes in [paced] what it was asked. Disposed at the end of the test unless
/// [disposed] says the test does it.
Future<_Controller> _load({
  _Options options = _quick,
  Duration pace = Duration.zero,
  List<(_State, int)>? paced,
  bool disposed = false,
}) async {
  var seed = 0;
  final c = await SessionController.load(
    const _Turns(),
    _storage,
    newSeed: (_, _) => ++seed,
    newOptions: () => options,
    stats: _stats,
    nowMs: () => 0,
    opponent: Opponent(
      toMove: _computerToMove,
      move: _computerMove,
      pace: (state, move) {
        paced?.add((state, move));
        return pace;
      },
    ),
  );
  if (!disposed) addTearDown(c.dispose);
  return c;
}

/// Waits until the computer of [c] has played (or failed).
Future<void> _thought(_Controller c) async {
  while (c.thinking.value) {
    await Future<void>.delayed(const Duration(milliseconds: 5));
  }
}

/// Longer than the slow search, so that a move from a search that was not stopped would land.
Future<void> _pastTheSlowSearch() =>
    Future<void>.delayed(const Duration(milliseconds: 600));

/// The groups on disk once every save requested so far has landed.
Future<List<List<int>>> _savedGroups() async =>
    const SaveCodec(_Turns())
        .decode(await _storage.readJson('saves/turns.json'))!
        .session
        .groups;

/// The errors reported to Flutter during the test.
List<FlutterErrorDetails> _reported() {
  final reported = <FlutterErrorDetails>[];
  final previous = FlutterError.onError;
  FlutterError.onError = reported.add;
  addTearDown(() => FlutterError.onError = previous);
  return reported;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    _dir = Directory.systemTemp.createTempSync('session_opponent_test');
    _storage = _CountingStorage(_dir);
    _stats = await StatsController.load(_storage);
  });

  tearDown(() async {
    // Stats saves are not awaited; a read waits for every write requested before it.
    await _storage.readJson('stats.json');
    _dir.deleteSync(recursive: true);
  });

  test("the reply is played as its own group, saved, once the computer's pace is over", () async {
    final paced = <(_State, int)>[];
    final c = await _load(
      pace: const Duration(milliseconds: 200),
      paced: paced,
    );
    final notified = <int>[];
    final since = Stopwatch()..start();
    Duration? landed;
    c.addListener(() {
      notified.add(c.state.moves);
      if (c.state.moves == 2) landed = since.elapsed;
    });
    expect(c.play([1]), [(computer: true, moves: 1)]);
    expect(c.thinking.value, isTrue);
    await _thought(c);
    expect(notified, [1, 2]);
    expect(landed, greaterThanOrEqualTo(const Duration(milliseconds: 200)));
    expect(paced, [((computer: true, moves: 1), 2)]);
    expect(await _savedGroups(), [
      [1],
      [2],
    ]);
    expect(c.play([1]), isNotNull, reason: "the player's turn again");
  });

  test(
    'the search counts toward the pace: a slow one plays when done',
    () async {
      final since = Stopwatch()..start();
      late Duration asked;
      Duration? landed;
      final c = await SessionController.load(
        const _Turns(),
        _storage,
        newOptions: () => _slow,
        opponent: Opponent(
          toMove: _computerToMove,
          move: _computerMove,
          pace: (_, _) {
            asked = since.elapsed;
            return const Duration(milliseconds: 250);
          },
        ),
      );
      addTearDown(c.dispose);
      c
        ..addListener(() {
          if (c.state.moves == 2) landed = since.elapsed;
        })
        ..play([1]);
      await _thought(c);
      // The search took 300 ms, past the 250 ms pace: no wait is left after it.
      expect(landed! - asked, lessThan(const Duration(milliseconds: 250)));
    },
  );

  test('the player cannot move while the computer thinks', () async {
    final c = await _load(options: _slow);
    var calls = 0;
    c.addListener(() => calls++);
    c.play([1]);
    expect(c.play([1]), isNull);
    expect(c.play([2]), isNull, reason: "not even the computer's own move");
    expect(calls, 1);
    await _thought(c);
    expect(c.play([1]), isNotNull);
  });

  test("undo while it thinks stops it and takes back the player's move, with one save", () async {
    final c = await _load(options: _slow);
    c.play([1]);
    await Future<void>.delayed(const Duration(milliseconds: 50));
    final saves = _storage.saves;
    var calls = 0;
    c.addListener(() => calls++);
    expect(c.undo(), isTrue);
    expect((c.thinking.value, c.state.moves, c.started), (false, 0, true));
    expect((_storage.saves - saves, calls), (1, 1));
    await _pastTheSlowSearch();
    expect(c.state.moves, 0, reason: 'no late move landed');
    expect(await _savedGroups(), isEmpty);
  });

  test("undo after the reply takes back the reply and the player's move, with one save", () async {
    final c = await _load();
    for (var round = 0; round < 2; round++) {
      c.play([1]);
      await _thought(c);
    }
    expect(c.state.moves, 4);
    final saves = _storage.saves;
    var calls = 0;
    c.addListener(() => calls++);
    expect(c.undo(), isTrue);
    expect((c.state.moves, c.thinking.value), (2, false));
    expect((_storage.saves - saves, calls), (1, 1));
    expect(await _savedGroups(), [
      [1],
      [2],
    ]);
    expect(c.undo(), isTrue);
    expect((c.state.moves, c.undo()), (0, false));
  });

  test(
    'dispose stops it, no late move lands, and a resumed game starts it again',
    () async {
      final c = await _load(options: _slow, disposed: true);
      c.play([1]);
      await Future<void>.delayed(const Duration(milliseconds: 50));
      c.dispose();
      await _savedGroups();
      final saves = _storage.saves;
      await _pastTheSlowSearch();
      expect(_storage.saves, saves, reason: 'nothing saved after dispose');
      expect(await _savedGroups(), [
        [1],
      ]);

      final resumed = await _load();
      expect(resumed.thinking.value, isTrue);
      expect(resumed.play([1]), isNull);
      await _thought(resumed);
      expect(resumed.state.moves, 2);
      expect(await _savedGroups(), [
        [1],
        [2],
      ]);
    },
  );

  test(
    'new game stops it, no late move lands, and the abandoned game counts',
    () async {
      final c = await _load(options: _slow);
      c.play([1]);
      await Future<void>.delayed(const Duration(milliseconds: 50));
      c.newGame();
      expect((c.thinking.value, c.started, c.state.moves), (false, false, 0));
      await _pastTheSlowSearch();
      expect(c.state.moves, 0, reason: 'no late move landed');
      expect(await _savedGroups(), isEmpty);
      expect(_stats.stats.of('turns', 'bot'), (
        played: 1,
        won: 0,
        drawn: 0,
        bestMs: null,
      ));
    },
  );

  test(
    "a search that throws is reported; undo takes back the player's move",
    () async {
      final reported = _reported();
      final c = await _load(options: (computer: true, thinkMs: _fails));
      c.play([1]);
      await _thought(c);
      expect(reported.single.exception.toString(), contains('search broke'));
      expect(c.state.moves, 1);
      expect(c.play([1]), isNull, reason: "still the computer's turn");
      expect(c.undo(), isTrue);
      expect(c.state.moves, 0);
    },
  );

  test('a move the rules refuse the computer is reported', () async {
    final reported = _reported();
    final c = await _load(options: (computer: true, thinkMs: _refused));
    c.play([1]);
    await _thought(c);
    expect(reported.single.exception.toString(), contains('refused move: 1'));
    expect(c.state.moves, 1);
  });

  test("the computer's move that ends the game is saved and counted", () async {
    final c = await _load();
    for (var round = 0; round < 3; round++) {
      c.play([1]);
      await _thought(c);
    }
    expect(
      (c.outcome, c.canUndo, c.thinking.value),
      (Outcome.lost, false, false),
    );
    expect(await _savedGroups(), hasLength(6));
    expect(_stats.stats.of('turns', 'bot').played, 1);
  });

  test(
    'a game between two players never starts it; undo takes back one move',
    () async {
      final c = await _load(options: (computer: false, thinkMs: 0));
      expect(c.play([1]), isNotNull);
      expect(c.thinking.value, isFalse);
      expect(c.play([1]), isNotNull, reason: 'the second player moves');
      expect(c.undo(), isTrue);
      expect(c.state.moves, 1);
    },
  );
}
