import 'dart:convert';
import 'dart:math' as math;

import 'package:plainsimplegames_core/engine/rng.dart';
import 'package:plainsimplegames_core/engine/rules.dart';
import 'package:plainsimplegames_core/engine/save_codec.dart';
import 'package:plainsimplegames_core/engine/session.dart';
import 'package:plainsimplegames_core/games/klondike/deal.dart';
import 'package:plainsimplegames_core/games/klondike/move.dart';
import 'package:plainsimplegames_core/games/klondike/options.dart';
import 'package:plainsimplegames_core/games/klondike/state.dart';
import 'package:test/test.dart';

import '../games/klondike/fixtures.dart';
import 'klondike_games.dart';

typedef _Klondike =
    Session<KlondikeOptions, KlondikeDeal, KlondikeState, KlondikeMove>;

final _codec = SaveCodec(rules);
const _drawOne = KlondikeOptions(draw: DrawCount.one);
const _drawThree = KlondikeOptions(draw: DrawCount.three);
const _draw = KlondikeMove.draw();
final _keys =
    'format game rules options seed deal started groups hash elapsedMs'.split(
      ' ',
    );

_Klondike _newGame(KlondikeOptions options, int seed) => Session(
  rules: rules,
  options: options,
  seed: seed,
  deal: rules.deal(options, seed),
);

/// A game of [count] random moves of deal 42, played in groups of 1, 2, 3, 4, 1, … moves.
_Klondike _midGame(KlondikeOptions options, [int count = 30]) {
  final session = _newGame(options, 42);
  final line = randomLine(options, 42, count);
  var i = 0;
  for (var size = 1; i < line.length; size = size % 4 + 1) {
    final end = math.min(i + size, line.length);
    expect(session.play(line.sublist(i, end)), isNotNull);
    i = end;
  }
  return session;
}

/// [session]'s save as `AppStorage` writes and reads it: encoded, then through JSON text.
Map<String, Object?> _save(_Klondike session, {int elapsedMs = 0}) =>
    jsonDecode(jsonEncode(_codec.encode(session, elapsedMs: elapsedMs)))
        as Map<String, Object?>;

/// Expects [loaded] to be the game [saved] was, down to the states undo goes back through
/// (§7: undo works after a resume). Undoes both games to the start.
void _expectSameGame(_Klondike loaded, _Klondike saved) {
  expect(loaded.options.draw, saved.options.draw);
  expect(loaded.seed, saved.seed);
  expect(loaded.deal.cards, saved.deal.cards);
  expect(loaded.started, saved.started);
  expect(loaded.groups, saved.groups);
  expect(snapshot(loaded.state), snapshot(saved.state));
  expect(loaded.canRedo, isFalse, reason: 'redo is not saved');
  while (saved.undo()) {
    expect(loaded.undo(), isTrue);
    expect(snapshot(loaded.state), snapshot(saved.state));
  }
  expect(loaded.undo(), isFalse);
}

/// The won game of [winnable]: 50 groups of one move, then the rest as one group, the way
/// auto-complete plays it.
_Klondike _wonGame() {
  final session = Session(
    rules: rules,
    options: _drawOne,
    seed: 0,
    deal: winnable,
  );
  for (final m in winningLine.take(50)) {
    session.play([m]);
  }
  session.play(winningLine.sublist(50));
  expect(rules.outcome(session.state), Outcome.won);
  return session;
}

void main() {
  group('a save', () {
    test('has the shape of ARCHITECTURE.md §7, keys in that order', () {
      final session = _newGame(_drawThree, 4711);
      final fresh = _codec.encode(session, elapsedMs: 84210);
      expect(fresh.keys, _keys);
      expect(fresh, {
        'format': 1,
        'game': 'klondike',
        'rules': 1,
        'options': {'draw': 3},
        'seed': 4711,
        'deal': rules.deal(_drawThree, 4711).cards,
        'started': false,
        'groups': <Object?>[],
        'hash': rules.hash(session.startState),
        'elapsedMs': 84210,
      });

      session
        ..play([_draw])
        ..play([_draw, _draw]);
      final played = _codec.encode(session, elapsedMs: 0);
      expect(played['started'], isTrue);
      expect(played['groups'], [
        [1],
        [1, 1],
      ]);
      expect(played['hash'], rules.hash(session.state));
    });
  });

  group('round trip', () {
    test('a fresh game loads fresh, at the start of the same deal', () {
      final saved = _newGame(_drawOne, 4711);
      final loaded = _codec.decode(_save(saved, elapsedMs: 1234))!;
      expect(loaded.elapsedMs, 1234);
      expect(loaded.session.state, same(loaded.session.startState));
      _expectSameGame(loaded.session, saved);
    });

    for (final options in [_drawOne, _drawThree]) {
      test(
        'draw ${options.draw.cards}: a game in progress, and undo after it',
        () {
          final saved = _midGame(options);
          final file = _save(saved, elapsedMs: 84210);
          final loaded = _codec.decode(file)!;
          expect(loaded.elapsedMs, 84210);
          expect(
            _save(loaded.session, elapsedMs: 84210),
            file,
            reason: 'saving a loaded game writes the same file',
          );
          _expectSameGame(loaded.session, saved);
        },
      );
    }

    test('after undo: only the groups still played, and no redo', () {
      final saved = _midGame(_drawThree)
        ..undo()
        ..undo();
      expect(saved.canRedo, isTrue);
      _expectSameGame(_codec.decode(_save(saved))!.session, saved);
    });

    test('after a restart or undoing every group: started, no groups', () {
      final restarted = _midGame(_drawOne)..restart();
      final undone = _newGame(_drawOne, 42)..play([_draw]);
      undone.undo();
      for (final saved in [restarted, undone]) {
        final loaded = _codec.decode(_save(saved))!.session;
        expect(loaded.started, isTrue);
        expect(loaded.groups, isEmpty);
        _expectSameGame(loaded, saved);
      }
    });

    test('a won game loads, still won: dropping it is up to the app (§6)', () {
      final saved = _wonGame();
      final loaded = _codec.decode(_save(saved))!.session;
      expect(rules.outcome(loaded.state), Outcome.won);
      expect(loaded.groups, hasLength(51));
      expect((loaded.canUndo, loaded.restart()), (false, false));
      _expectSameGame(loaded, saved);
    });

    test('the bounds of seed and elapsedMs load', () {
      final valid = _save(_midGame(_drawOne, 6));
      for (final (key, value) in [
        ('seed', 0),
        ('seed', 0xFFFFFFFF),
        ('elapsedMs', 0),
        ('elapsedMs', 1 << 40),
      ]) {
        final loaded = _codec.decode({...valid, key: value});
        expect(loaded, isNotNull, reason: '$key: $value');
        if (key == 'seed') expect(loaded!.session.seed, value);
        if (key == 'elapsedMs') expect(loaded!.elapsedMs, value);
      }
    });
  });

  group('refused: null, never a throw', () {
    late Map<String, Object?> valid;
    late List<Object?> groups;
    setUp(() {
      valid = _save(_midGame(_drawThree, 12));
      groups = valid['groups']! as List<Object?>;
    });

    void refused(Map<String, Object?> save, [String? reason]) =>
        expect(_codec.decode(save), isNull, reason: reason);

    test('the valid save the tests below damage loads', () {
      expect(valid.keys, _keys);
      expect(valid['started'], isTrue);
      expect(groups, isNotEmpty);
      expect(_codec.decode(valid), isNotNull);
    });

    test('anything but a map', () {
      final notMaps = <Object?>[
        null,
        1,
        1.5,
        'save',
        true,
        [],
        [valid],
      ];
      for (final json in notMaps) {
        expect(_codec.decode(json), isNull, reason: '$json');
      }
    });

    test('a key missing, or one too many', () {
      for (final key in _keys) {
        refused({...valid}..remove(key), key);
      }
      refused({...valid, 'note': 'x'});
      refused({...valid, 'Hash': valid['hash']}..remove('hash'));
    });

    test('a value of the wrong type or shape, for every key', () {
      // As a file gives them. None is right for any key: wrong types, extra nesting, an empty
      // group, no move codes, options and deals the game refuses with a FormatException.
      final wrong = [
        ...jsonDecode(
          '[null, false, -1, 1.5, "", "klondike!", [], [null], [[]], [[-1]], [[1.0]], '
          '[[[1]]], {}, {"draw": 2}, {"draw": "3"}, {"draw": 3, "scoring": false}, '
          '{"1": 1}]',
        ) as List<Object?>,
        [for (var c = 0; c < 52; c++) c ~/ 2],
        [for (var c = 0; c < 51; c++) c],
        [for (var c = 1; c <= 52; c++) c],
      ];
      for (final key in _keys) {
        for (final value in wrong) {
          refused({...valid, key: value}, '$key: $value');
        }
      }
    });

    test('an int out of range, another format, game or rules version', () {
      for (final (key, value) in [
        ('seed', -1),
        ('seed', 1 << 32),
        ('elapsedMs', -1),
        ('hash', -1),
        ('hash', 1 << 32),
        ('format', 0),
        ('format', 2),
        ('game', 'minesweeper'),
        ('game', 'Klondike'),
        ('rules', 0),
        ('rules', 2),
      ]) {
        refused({...valid, key: value}, '$key: $value');
      }
    });

    test('numbers that JSON reads as doubles: 1.0, 1e3, huge ones', () {
      final text = jsonEncode(valid);
      final seed = '"seed":${valid['seed']},';
      for (final (from, to) in [
        ('"format":1,', '"format":1.0,'),
        ('"rules":1,', '"rules":1e0,'),
        (seed, '"seed":12.0,'),
        (seed, '"seed":100000000000000000000000,'),
        ('"elapsedMs":0}', '"elapsedMs":1e3}'),
        ('"groups":[', '"groups":[[100000000000000000000000],'),
      ]) {
        expect(text, contains(from));
        final json = jsonDecode(text.replaceFirst(from, to));
        expect(_codec.decode(json), isNull, reason: to);
      }
    });

    test('a move code that is no move, first or last in the groups', () {
      // Kind bits 3, a draw with other bits set, codes outside [0, 2^14).
      for (final code in [3, 5, -1, 1 << 14, 1 << 32, 1 << 62]) {
        final (alone, afterDraw) = ([code], [1, code]);
        refused({
          ...valid,
          'groups': [alone, ...groups],
        }, '$code first');
        refused({
          ...valid,
          'groups': [...groups, afterDraw],
        }, '$code last');
      }
    });

    test('an illegal move, even with a hash that matches it', () {
      final fresh = _newGame(_drawThree, 42);
      // Column 6 shows one card; moving two would take a face-down one.
      final illegal = move(12, 6, 2);
      expect(rules.isLegal(fresh.state, illegal), isFalse);
      final group = [illegal.code];
      refused({
        ..._save(fresh),
        'started': true,
        'groups': [group],
        'hash': rules.hash(rules.apply(fresh.state, illegal)),
      });
    });

    test('an empty group, which changes nothing', () {
      refused({
        ...valid,
        'groups': [...groups, <Object?>[]],
      });
    });

    test('a move after a win, even with a hash that matches it', () {
      final won = _wonGame();
      final file = _save(won);
      expect(_codec.decode(file), isNotNull);
      // The king of spades onto an empty column: legal in a game still being played.
      final after = move(5, 12);
      final group = [after.code];
      final played = file['groups']! as List<Object?>;
      refused({
        ...file,
        'groups': [...played, group],
        'hash': rules.hash(rules.apply(won.state, after)),
      });
    });

    test('groups in a game that is not started', () {
      refused({...valid, 'started': false});
    });

    test('a hash that does not match the replay', () {
      final hash = valid['hash']! as int;
      final start = rules.start(_drawThree, rules.deal(_drawThree, 42));
      refused({...valid, 'hash': hash ^ 1});
      refused({...valid, 'hash': rules.hash(start)});
      refused({...valid, 'groups': groups.sublist(0, groups.length - 1)});
      refused({...valid, 'options': rules.encodeOptions(_drawOne)});
    });

    test('random damage to the file text', () {
      final text = jsonEncode(valid);
      const alphabet = '0123456789-.e,:[]{}" ';
      final rng = Rng(7);
      var parsed = 0;
      for (var i = 0; i < 3000; i++) {
        final chars = text.split('');
        for (var n = rng.nextInt(3); n >= 0; n--) {
          chars[rng.nextInt(chars.length)] =
              alphabet[rng.nextInt(alphabet.length)];
        }
        final Object? json;
        try {
          json = jsonDecode(chars.join());
        } on FormatException {
          continue;
        }
        parsed++;
        expect(() => _codec.decode(json), returnsNormally, reason: '$json');
      }
      expect(parsed, greaterThan(500), reason: 'enough damage is still JSON');
    });
  });
}
