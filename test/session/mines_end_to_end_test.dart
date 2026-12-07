import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:plainsimplegames/platform/storage.dart';
import 'package:plainsimplegames/session/session_controller.dart';
import 'package:plainsimplegames/session/stats.dart';
import 'package:plainsimplegames_core/engine/rules.dart';
import 'package:plainsimplegames_core/engine/save_codec.dart';
import 'package:plainsimplegames_core/games/mines/grid.dart';
import 'package:plainsimplegames_core/games/mines/move.dart';
import 'package:plainsimplegames_core/games/mines/options.dart';
import 'package:plainsimplegames_core/games/mines/rules.dart';
import 'package:plainsimplegames_core/games/mines/state.dart';

/// Minesweeper (Easy) through the real [SessionController]: first-move deal in an isolate,
/// play to the end, save and resume (docs/games/mines.md §4.4, §9, §11).
typedef _C = SessionController<MinesOptions, dynamic, MinesState, MinesMove>;

const _rules = MinesRules();
const _noGuess = MinesOptions(width: 9, height: 9, mines: 10, noGuess: true);
const _plain = MinesOptions(width: 9, height: 9, mines: 10, noGuess: false);

late Directory _dir;
late AppStorage _storage;
late StatsController _stats;

Future<_C> _load() async {
  var seed = 0;
  final c =
      await SessionController.load<
        MinesOptions,
        dynamic,
        MinesState,
        MinesMove
      >(
        _rules,
        _storage,
        newSeed: (_, _) => ++seed,
        stats: _stats,
        nowMs: () => 1000,
        withoutCheck: (o) => _plain,
      );
  addTearDown(c.dispose);
  return c;
}

Future<void> _dealt(_C c) async {
  while (c.generating.value) {
    await Future<void>.delayed(const Duration(milliseconds: 5));
  }
}

/// Starts the game with a reveal of [cell] and waits for the deal.
Future<void> _start(_C c, int cell) async {
  expect(c.play([MinesMove.reveal(cell)]), isNull);
  expect(c.generating.value, isTrue);
  await _dealt(c);
}

bool _isMine(MinesState s, int i) => s.cells[i] & mineBit != 0;

Future<MinesState?> _saved() async {
  final saved = SaveCodec(_rules)
      .decode(await _storage.readJson('saves/mines.json'));
  return saved?.session.state;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    _dir = Directory.systemTemp.createTempSync('mines_end_to_end_test');
    _storage = AppStorage(_dir);
    _stats = await StatsController.load(_storage);
  });

  tearDown(() => _dir.deleteSync(recursive: true));

  test('new game is empty; first reveal deals a no-guess board', () async {
    final c = await _load();
    expect(c.state.dealt, isFalse);
    expect(c.started, isFalse);
    expect(c.rules.statsKey(_noGuess), 'easy');

    await _start(c, 40);
    expect(c.started, isTrue);
    expect(c.state.dealt, isTrue);
    expect(c.state.opened, greaterThan(0));
    expect(c.state.cells[40] & openBit, isNot(0), reason: 'first cell open');
    expect(_isMine(c.state, 40), isFalse);
    expect(c.outcome, Outcome.playing);
    expect(
      List.generate(81, (i) => i).where((i) => _isMine(c.state, i)),
      hasLength(10),
    );
  });

  test('play to a win, recorded once', () async {
    final c = await _load();
    await _start(c, 0);
    for (var i = 0; i < 81; i++) {
      if (!_isMine(c.state, i) && c.state.cells[i] & openBit == 0) {
        expect(c.play([MinesMove.reveal(i)]), isNotNull);
      }
    }
    expect(c.outcome, Outcome.won);
    await _saved();
    expect(_stats.stats.of('mines', 'easy').won, 1);
    expect(_stats.stats.of('mines', 'easy').played, 1);
  });

  test('play to a loss on a mine', () async {
    final c = await _load();
    await _start(c, 0);
    final mine = List.generate(
      81,
      (i) => i,
    ).firstWhere((i) => _isMine(c.state, i));
    expect(c.play([MinesMove.reveal(mine)]), isNotNull);
    expect(c.outcome, Outcome.lost);
    expect(c.state.exploded, mine);
    expect(c.play([const MinesMove.reveal(0)]), isNull);
    await _saved();
    expect(_stats.stats.of('mines', 'easy').won, 0);
    expect(_stats.stats.of('mines', 'easy').played, 1);
  });

  test(
    'save and resume give the same state, before and after the deal',
    () async {
      final c = await _load();
      await _start(c, 20);
      c.play([const MinesMove.flag(80, on: true)]);
      await _saved();
      final resumed = await _load();
      expect(resumed.seed, c.seed);
      expect(resumed.started, isTrue);
      expect(_rules.hash(resumed.state), _rules.hash(c.state));
      expect(resumed.state.flags, c.state.flags);
      expect(resumed.state.dealt, isTrue);
    },
  );

  test('resume of a fresh game stays fresh', () async {
    final c = await _load();
    await _saved();
    final resumed = await _load();
    expect(resumed.started, isFalse);
    expect(resumed.state.dealt, isFalse);
    expect(resumed.seed, c.seed);
  });

  test('cancel stays fresh with a new seed', () async {
    final c = await _load();
    final seed = c.seed;
    c.play([const MinesMove.reveal(40)]);
    expect(c.generating.value, isTrue);
    c.cancel();
    expect(c.generating.value, isFalse);
    expect(c.started, isFalse);
    expect(c.state.dealt, isFalse);
    expect(c.seed, isNot(seed));
    await _saved();
    expect((await _saved())!.dealt, isFalse);
    await Future<void>.delayed(const Duration(milliseconds: 100));
    expect(c.state.dealt, isFalse, reason: 'a late deal is dropped');
  });

  test('play without check deals a plain board with noGuess off', () async {
    final c = await _load();
    c.play([const MinesMove.reveal(40)]);
    c.playWithoutCheck();
    await _dealt(c).timeout(const Duration(seconds: 5));
    expect(c.started, isTrue);
    expect(c.state.dealt, isTrue);
    expect(c.state.cells[40] & openBit, isNot(0));
    final saved = SaveCodec(_rules)
        .decode(await _storage.readJson('saves/mines.json'))!;
    expect(saved.session.options.noGuess, isFalse);
  });
}
