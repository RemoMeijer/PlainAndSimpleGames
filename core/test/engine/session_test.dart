import 'package:plainsimplegames_core/engine/rng.dart';
import 'package:plainsimplegames_core/engine/rules.dart';
import 'package:plainsimplegames_core/engine/session.dart';
import 'package:plainsimplegames_core/games/klondike/deal.dart';
import 'package:plainsimplegames_core/games/klondike/move.dart';
import 'package:plainsimplegames_core/games/klondike/options.dart';
import 'package:plainsimplegames_core/games/klondike/state.dart';
import 'package:test/test.dart';

import '../games/klondike/fixtures.dart';

typedef _Klondike =
    Session<KlondikeOptions, KlondikeDeal, KlondikeState, KlondikeMove>;

const _options = KlondikeOptions(draw: DrawCount.one);
const _seed = 4711;
const _draw = KlondikeMove.draw();
const _recycle = KlondikeMove.recycle();

_Klondike _newGame([int seed = _seed]) => Session(
  rules: rules,
  options: _options,
  seed: seed,
  deal: rules.deal(_options, seed),
);

/// [count] legal moves from the start of deal [seed], each picked by `Rng(seed)` among the
/// legal ones in code order: a real line of play with draws and card moves mixed.
List<KlondikeMove> _randomLine(int seed, int count) {
  var s = rules.start(_options, rules.deal(_options, seed));
  final rng = Rng(seed);
  final line = <KlondikeMove>[];
  for (var i = 0; i < count; i++) {
    final legal = legalMoves(s);
    final m = legal[rng.nextInt(legal.length)];
    line.add(m);
    s = rules.apply(s, m);
  }
  return line;
}

/// A deal that plays out to a win without a choice. Sheet §4: the columns take the first 28
/// cards (1 to 7 each, the last one on top) and the stock the rest (the last drawn first).
/// Each column is a run of one suit with its lowest card on top; the stock gives the hearts
/// from 3 and then the spades in foundation order.
final _winnable = KlondikeDeal.decode(
  cards(
    'Kd  2h Ah  Qd Jd Td  9d 8d 7d 6d  5d 4d 3d 2d Ad  Kc Qc Jc Tc 9c 8c  '
    '7c 6c 5c 4c 3c 2c Ac  '
    'Ks Qs Js Ts 9s 8s 7s 6s 5s 4s 3s 2s As  Kh Qh Jh Th 9h 8h 7h 6h 5h 4h 3h',
  ),
);

/// The 76 moves that win [_winnable]: each column onto its foundation, then every stock card
/// drawn and put up.
final _winningLine = [
  for (final (from, count, to) in const [
    (12, 7, 2),
    (11, 6, 2),
    (10, 5, 3),
    (9, 4, 3),
    (8, 3, 3),
    (6, 1, 3),
    (7, 2, 4),
  ])
    for (var i = 0; i < count; i++) move(from, to),
  for (var i = 0; i < 11; i++) ...[_draw, move(1, 4)],
  for (var i = 0; i < 13; i++) ...[_draw, move(1, 5)],
];

/// Klondike, except that the game is lost once [limit] moves were played. Klondike's own
/// `isLegal` refuses every move after a win, which would hide a session that lets moves follow
/// the end of a game; here they stay legal, so only the session can refuse them.
final class _LostAfter
    implements
        Rules<KlondikeOptions, KlondikeDeal, KlondikeState, KlondikeMove> {
  const _LostAfter(this.limit);

  final int limit;

  @override
  Outcome outcome(KlondikeState s) =>
      s.moves >= limit ? Outcome.lost : Outcome.playing;

  @override
  String get id => rules.id;
  @override
  int get rulesVersion => rules.rulesVersion;
  @override
  KlondikeOptions get defaultOptions => rules.defaultOptions;
  @override
  Object? encodeOptions(KlondikeOptions o) => rules.encodeOptions(o);
  @override
  KlondikeOptions decodeOptions(Object? json) => rules.decodeOptions(json);
  @override
  String statsKey(KlondikeOptions o) => rules.statsKey(o);
  @override
  KlondikeDeal deal(KlondikeOptions o, int seed) => rules.deal(o, seed);
  @override
  Object? encodeDeal(KlondikeDeal d) => rules.encodeDeal(d);
  @override
  KlondikeDeal decodeDeal(Object? json) => rules.decodeDeal(json);
  @override
  KlondikeState start(KlondikeOptions o, KlondikeDeal deal) =>
      rules.start(o, deal);
  @override
  int encodeMove(KlondikeMove m) => rules.encodeMove(m);
  @override
  KlondikeMove? decodeMove(int code) => rules.decodeMove(code);
  @override
  bool isLegal(KlondikeState s, KlondikeMove m) => rules.isLegal(s, m);
  @override
  KlondikeState apply(KlondikeState s, KlondikeMove m) => rules.apply(s, m);
  @override
  int hash(KlondikeState s) => rules.hash(s);
}

void main() {
  group('a new session', () {
    test('is at the start state of its deal, not started, with no groups', () {
      final session = _newGame();
      final deal = rules.deal(_options, _seed);
      expect(session.deal.cards, deal.cards);
      expect((session.options, session.seed), (_options, _seed));
      expect(
        snapshot(session.startState),
        snapshot(rules.start(_options, deal)),
      );
      expect(session.state, same(session.startState));
      expect(session.started, isFalse);
      expect(session.groups, isEmpty);
      expect((session.canUndo, session.canRedo), (false, false));
    });

    test('uses the deal it is given, not one made from the seed (§7)', () {
      final other = rules.deal(_options, 42);
      final session = Session(
        rules: rules,
        options: _options,
        seed: _seed,
        deal: other,
      );
      expect(
        snapshot(session.startState),
        snapshot(rules.start(_options, other)),
      );
    });
  });

  group('play', () {
    test(
      'a group: the state after each move, in order, and only one group',
      () {
        final session = _newGame();
        final group = _randomLine(_seed, 6);
        var expected = session.state;
        final steps = session.play(group)!;
        expect(steps, hasLength(group.length));
        for (final (i, m) in group.indexed) {
          expected = rules.apply(expected, m);
          expect(snapshot(steps[i]), snapshot(expected), reason: 'step $i');
        }
        expect(session.state, same(steps.last));
        expect(session.groups, [group]);
        expect(session.started, isTrue);
      },
    );

    test('an empty group, an illegal move or a garbage code is refused', () {
      final session = _newGame();
      final fresh = session.state;
      // The waste is empty at the start; code 3 has kind bits 3; -1 is no code at all.
      for (final group in [
        <KlondikeMove>[],
        [move(1, 6)],
        [cast(3)],
        [cast(-1)],
        [_draw, cast(1 << 20)],
        [_draw, _recycle],
      ]) {
        expect(session.play(group), isNull, reason: '$group');
      }
      expect(session.state, same(fresh));
      expect(session.groups, isEmpty);
      expect(session.started, isFalse);

      session.play([_draw]);
      final before = session.state;
      expect(session.play([_draw, _draw, _recycle]), isNull);
      expect(session.state, same(before));
      expect(session.groups, [
        [_draw],
      ]);
    });

    test('the groups are a read-only record of the moves, oldest first', () {
      final session = _newGame();
      final first = [_draw, _draw];
      session.play(first);
      session.play([_draw]);
      first[0] = _recycle;
      first.add(_draw);
      expect(session.groups, [
        [_draw, _draw],
        [_draw],
      ], reason: 'the list passed to play is copied');
      expect(() => session.groups.add([_draw]), throwsUnsupportedError);
      expect(() => session.groups.first.add(_draw), throwsUnsupportedError);
      expect(session.groups, hasLength(2));
    });
  });

  group('the end of a game', () {
    _Klondike lostAfter(int limit) => Session(
      rules: _LostAfter(limit),
      options: _options,
      seed: _seed,
      deal: rules.deal(_options, _seed),
    );

    test('no move follows the end, not even later in the same group', () {
      final session = lostAfter(2);
      final fresh = session.state;
      expect(session.play([_draw, _draw, _draw]), isNull);
      expect(session.state, same(fresh));
      expect(session.started, isFalse);

      expect(session.play([_draw, _draw]), hasLength(2));
      final end = session.state;
      expect(session.rules.outcome(end), Outcome.lost);
      expect(
        rules.isLegal(end, _draw),
        isTrue,
        reason: 'only the end stops it',
      );
      expect(session.play([_draw]), isNull);
      expect(session.state, same(end));
      expect(session.groups, hasLength(1));
    });

    test('a finished game can be neither undone nor restarted (§6)', () {
      final session = lostAfter(3)
        ..play([_draw])
        ..play([_draw, _draw]);
      final end = session.state;
      expect(session.canUndo, isFalse);
      expect(session.undo(), isFalse);
      expect(session.restart(), isFalse);
      expect(session.state, same(end));
      expect(session.groups, hasLength(2));
      expect(session.canRedo, isFalse);
    });

    test('a won Klondike game takes no move, undo or restart (sheet §9)', () {
      final session = Session(
        rules: rules,
        options: _options,
        seed: 0,
        deal: _winnable,
      );
      for (final m in _winningLine.take(50)) {
        expect(session.play([m]), isNotNull, reason: '$m');
      }
      expect(session.canUndo, isTrue);
      // The rest as one group, the way auto-complete plays it.
      final steps = session.play(_winningLine.sublist(50))!;
      expect(steps, hasLength(26));
      final won = session.state;
      expect(won, same(steps.last));
      expect(rules.outcome(won), Outcome.won);
      expect(rules.outcome(steps[24]), Outcome.playing);

      expect(session.play([_draw]), isNull);
      expect(session.play([move(5, 12)]), isNull);
      expect((session.canUndo, session.undo()), (false, false));
      expect(session.restart(), isFalse);
      expect(session.state, same(won));
      expect(session.groups, hasLength(51));
    });
  });

  group('undo and redo', () {
    test('step back and forth through the exact states, a group at a time', () {
      final session = _newGame();
      expect((session.undo(), session.redo()), (false, false));
      final one = [_draw];
      final two = [_draw, _draw];
      session.play(one);
      final afterOne = session.state;
      session.play(two);
      final afterTwo = session.state;

      expect(session.undo(), isTrue);
      expect(session.state, same(afterOne));
      expect(session.groups, [one]);
      expect((session.canUndo, session.canRedo), (true, true));
      expect(session.undo(), isTrue);
      expect(session.state, same(session.startState));
      expect(session.groups, isEmpty);
      expect((session.canUndo, session.undo()), (false, false));
      expect(session.state, same(session.startState));
      expect(session.started, isTrue, reason: 'undo keeps started');

      // The most recently undone group comes back first.
      expect(session.redo(), isTrue);
      expect(session.state, same(afterOne));
      expect(session.redo(), isTrue);
      expect(session.state, same(afterTwo));
      expect(session.groups, [one, two]);
      expect((session.canRedo, session.redo()), (false, false));
      expect(session.state, same(afterTwo));
    });

    test('a new group clears redo; a refused one does not', () {
      final session = _newGame()
        ..play([_draw])
        ..play([_draw]);
      session.undo();
      expect(session.play([_recycle]), isNull);
      expect(session.canRedo, isTrue);

      final steps = session.play([_draw, _draw])!;
      expect(session.canRedo, isFalse);
      expect(session.redo(), isFalse);
      expect(session.state, same(steps.last));
      expect(session.groups, [
        [_draw],
        [_draw, _draw],
      ]);
    });
  });

  group('restart', () {
    test('goes back to the start, keeps started, clears groups and redo', () {
      final session = _newGame()
        ..play([_draw])
        ..play([_draw, _draw]);
      session.undo();
      expect(session.restart(), isTrue);
      expect(session.state, same(session.startState));
      expect(session.started, isTrue);
      expect(session.groups, isEmpty);
      expect((session.canUndo, session.canRedo), (false, false));
      expect((session.undo(), session.redo()), (false, false));
      expect(session.state, same(session.startState));
    });

    test('leaves a fresh game fresh', () {
      final session = _newGame();
      expect(session.restart(), isTrue);
      expect(session.started, isFalse);
      expect(session.state, same(session.startState));
    });
  });

  group('determinism', () {
    for (final seed in [_seed]) {
      test('seed $seed: same moves, same hash, however they are grouped', () {
        final line = _randomLine(seed, 40);
        final single = _newGame(seed);
        for (final m in line) {
          expect(single.play([m]), isNotNull);
        }
        final chunked = _newGame(seed);
        for (var i = 0; i < line.length; i += 7) {
          final end = i + 7 < line.length ? i + 7 : line.length;
          expect(chunked.play(line.sublist(i, end)), isNotNull);
        }
        var expected = rules.start(_options, rules.deal(_options, seed));
        for (final m in line) {
          expected = rules.apply(expected, m);
        }
        expect(rules.hash(single.state), rules.hash(expected));
        expect(rules.hash(chunked.state), rules.hash(expected));
        expect(snapshot(chunked.state), snapshot(single.state));
        expect(single.groups.expand((g) => g), line);
        expect(chunked.groups.expand((g) => g), line);
      });
    }
  });
}
