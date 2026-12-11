import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plainsimplegames/platform/storage.dart';
import 'package:plainsimplegames/session/session_controller.dart';
import 'package:plainsimplegames/session/stats.dart';
import 'package:plainsimplegames_core/engine/deals_on_first_move.dart';
import 'package:plainsimplegames_core/engine/rules.dart';
import 'package:plainsimplegames_core/engine/save_codec.dart';
import 'package:plainsimplegames_core/engine/session.dart';

/// Four cells, one mine; a move opens a safe cell. Deal: the mine's cell, or -1 for the empty
/// deal. Options: 0 = the slow, checked deal, 1 = the quick one ("without check").
typedef _State = ({int mine, int opened});

/// A game that deals on its first move (docs/ARCHITECTURE.md §4). Its checked deal takes
/// [slowMs] and then touches [marker], so a test can tell a killed isolate from a finished one.
final class _FirstTap
    implements Rules<int, int, _State, int>, DealsOnFirstMove<int, int, int> {
  const _FirstTap({this.slowMs = 0, this.marker, this.fails = false});

  final int slowMs;
  final String? marker;

  /// The deal throws, as a bug in a game's generator would.
  final bool fails;

  @override
  String get id => 'firsttap';
  @override
  int get rulesVersion => 1;
  @override
  int get defaultOptions => 0;
  @override
  Object? encodeOptions(int o) => o;
  @override
  int decodeOptions(Object? json) =>
      json == 0 || json == 1 ? json! as int : throw const FormatException('o');
  @override
  String statsKey(int o) => 'all';

  @override
  int deal(int o, int seed) => -1;
  @override
  int dealOnFirstMove(int o, int seed, int first) {
    if (fails) throw StateError('deal broke');
    if (o == 0 && slowMs > 0) {
      final watch = Stopwatch()..start();
      while (watch.elapsedMilliseconds < slowMs) {}
      if (marker != null) File(marker!).createSync();
    }
    if (first < 0 || first > 3) return -1;
    return (first + 1 + seed % 3) % 4;
  }

  @override
  Object? encodeDeal(int d) => d;
  @override
  int decodeDeal(Object? json) => json is int && json >= -1 && json < 4
      ? json
      : throw const FormatException('deal');
  @override
  _State start(int o, int deal) => (mine: deal, opened: 0);

  @override
  int encodeMove(int m) => m;
  @override
  int? decodeMove(int code) => code < 4 ? code : null;
  @override
  bool isLegal(_State s, int m) =>
      s.mine >= 0 && m >= 0 && m < 4 && m != s.mine && s.opened & (1 << m) == 0;
  @override
  _State apply(_State s, int m) => (mine: s.mine, opened: s.opened | 1 << m);
  @override
  Outcome outcome(_State s) => s.mine >= 0 && s.opened == 15 & ~(1 << s.mine)
      ? Outcome.won
      : Outcome.playing;
  @override
  int hash(_State s) => (s.mine + 1) * 16 + s.opened;
}

typedef _Controller = SessionController<int, int, _State, int>;

late Directory _dir;
late AppStorage _storage;
late StatsController _stats;
var _now = 0;

/// Loads the game from the test folder; disposed at the end of the test unless [disposed]
/// says the test does it.
Future<_Controller> _load([
  _FirstTap rules = const _FirstTap(),
  bool disposed = false,
]) async {
  var seed = 0;
  final c = await SessionController.load(
    rules,
    _storage,
    newSeed: (_, _) => ++seed,
    stats: _stats,
    nowMs: () => _now,
    withoutCheck: (_) => 1,
  );
  if (!disposed) addTearDown(c.dispose);
  return c;
}

/// Waits until [c] is no longer making a deal.
Future<void> _dealt(_Controller c) async {
  while (c.generating.value) {
    await Future<void>.delayed(const Duration(milliseconds: 5));
  }
}

/// The save on disk once every save requested so far has landed.
Future<({Session<int, int, _State, int> session, int elapsedMs})?>
_saved() async =>
    const SaveCodec(_FirstTap())
        .decode(await _storage.readJson('saves/firsttap.json'));

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    _dir = Directory.systemTemp.createTempSync('session_first_move_test');
    _storage = AppStorage(_dir);
    _stats = await StatsController.load(_storage);
    _now = 1000;
  });

  tearDown(() async {
    // A stats save may still be queued (they are not awaited); a read waits for every write
    // requested before it, so none lands in a deleted folder and fails in the next test.
    await _storage.readJson('stats.json');
    _dir.deleteSync(recursive: true);
  });

  test('a fresh game holds the empty deal, saved, and resumes fresh', () async {
    final c = await _load(const _FirstTap(), true);
    expect(c.state.mine, -1);
    expect(c.started, isFalse);
    expect((await _saved())!.session.deal, -1);
    c.dispose();

    final resumed = await _load();
    expect(resumed.started, isFalse);
    expect(resumed.seed, c.seed);
  });

  test(
    'the first group deals around its first move, then plays it first',
    () async {
      final c = await _load(const _FirstTap(), true);
      var calls = 0;
      c.addListener(() => calls++);
      expect(c.play([2]), isNull, reason: 'the deal comes later');
      expect(c.generating.value, isTrue);
      await _dealt(c);
      expect(calls, 1);
      expect(c.started, isTrue);
      expect(c.state, (
        mine: const _FirstTap().dealOnFirstMove(0, 1, 2),
        opened: 4,
      ));
      expect(c.play([2]), isNull, reason: 'now an ordinary, refused move');

      final saved = (await _saved())!.session;
      expect(saved.groups, [
        [2],
      ]);
      c.dispose();
      final resumed = await _load();
      expect(resumed.state, c.state);
    },
  );

  test(
    'the clock starts when the first group is played, not while dealing',
    () async {
      final c = await _load(const _FirstTap(slowMs: 100));
      c.play([0]);
      _now = 5000;
      await _dealt(c);
      _now = 7000;
      expect(c.elapsedMs, 2000);
    },
  );

  test('play is ignored while dealing', () async {
    final c = await _load(const _FirstTap(slowMs: 100));
    c.play([0]);
    expect(c.play([1]), isNull);
    await _dealt(c);
    expect(c.state.opened, 1, reason: 'only the first group was played');
  });

  test('cancel kills the deal and stays fresh with a new seed', () async {
    final marker = '${_dir.path}/dealt';
    final c = await _load(_FirstTap(slowMs: 300, marker: marker));
    var calls = 0;
    c.addListener(() => calls++);
    c.play([0]);
    await Future<void>.delayed(const Duration(milliseconds: 50));
    c.cancel();
    expect(c.generating.value, isFalse);
    expect(c.started, isFalse);
    expect(c.seed, 2);
    expect(calls, 1);
    await Future<void>.delayed(const Duration(milliseconds: 500));
    expect(File(marker).existsSync(), isFalse, reason: 'the isolate is dead');
    expect(c.started, isFalse);
    expect((await _saved())!.session.seed, 2);
  });

  test('dispose and new game kill the deal', () async {
    final marker = '${_dir.path}/dealt';
    final rules = _FirstTap(slowMs: 300, marker: marker);
    final c = await _load(rules, true);
    c.play([0]);
    await Future<void>.delayed(const Duration(milliseconds: 50));
    c.dispose();

    final d = await _load(rules);
    d.play([0]);
    await Future<void>.delayed(const Duration(milliseconds: 50));
    d.newGame();
    expect(d.generating.value, isFalse);
    await Future<void>.delayed(const Duration(milliseconds: 500));
    expect(File(marker).existsSync(), isFalse);
    expect(d.started, isFalse);
    expect(
      _stats.stats.of('firsttap', 'all').played,
      0,
      reason: 'nothing was abandoned',
    );
  });

  test('play without check deals the same move quickly', () async {
    final c = await _load(const _FirstTap(slowMs: 60000));
    c.play([3]);
    await Future<void>.delayed(const Duration(milliseconds: 50));
    c.playWithoutCheck();
    await _dealt(c).timeout(const Duration(seconds: 5));
    expect(c.started, isTrue);
    expect(c.state.opened, 8);
    expect((await _saved())!.session.options, 1);
  });

  test('a started game abandoned by new game counts as lost', () async {
    final c = await _load();
    c.play([0]);
    await _dealt(c);
    c.newGame();
    await _saved();
    expect(c.started, isFalse);
    expect(c.state.mine, -1);
    expect(_stats.stats.of('firsttap', 'all'), (
      played: 1,
      won: 0,
      drawn: 0,
      bestMs: null,
    ));
  });

  test('a deal that throws is reported and leaves the game fresh', () async {
    final reported = <FlutterErrorDetails>[];
    final previous = FlutterError.onError;
    FlutterError.onError = reported.add;
    addTearDown(() => FlutterError.onError = previous);
    final c = await _load(const _FirstTap(fails: true));
    c.play([0]);
    await _dealt(c);
    expect(c.started, isFalse);
    expect(reported.single.exception.toString(), contains('deal broke'));
  });
}
