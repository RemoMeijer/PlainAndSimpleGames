import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plainsimplegames/session/session_controller.dart';
import 'package:plainsimplegames_core/engine/rules.dart';
import 'package:plainsimplegames_core/games/klondike/deal.dart';
import 'package:plainsimplegames_core/games/klondike/move.dart';
import 'package:plainsimplegames_core/games/klondike/options.dart';
import 'package:plainsimplegames_core/games/klondike/rules.dart';
import 'package:plainsimplegames_core/games/klondike/state.dart';

typedef _Klondike =
    SessionController<
      KlondikeOptions,
      KlondikeDeal,
      KlondikeState,
      KlondikeMove
    >;

const _rules = KlondikeRules();
const _draw = KlondikeMove.draw();
const _recycle = KlondikeMove.recycle();

/// A Klondike controller whose games are dealt from [seeds], in order.
_Klondike _klondike([List<int> seeds = const [4711, 42]]) {
  final next = seeds.iterator;
  return SessionController(_rules, newSeed: () => (next..moveNext()).current);
}

/// The hash of the start of deal [seed] with the default options, built without the controller.
int _startHash(int seed) {
  final options = _rules.defaultOptions;
  return _rules.hash(_rules.start(options, _rules.deal(options, seed)));
}

/// How often [controller] has notified its listeners since this was called.
int Function() _notifications(Listenable controller) {
  var calls = 0;
  controller.addListener(() => calls++);
  return () => calls;
}

/// What the toolbar shows: (undo, redo, restart) enabled.
(bool, bool, bool) _buttons(
  SessionController<Object?, Object?, Object?, Object?> c,
) => (c.canUndo, c.canRedo, c.canRestart);

void main() {
  group('a new controller', () {
    test(
      'deals a fresh game from the seed source, with the default options',
      () {
        final c = _klondike();
        expect(c.seed, 4711);
        expect(_rules.hash(c.state), _startHash(4711));
        expect(c.state.draw, _rules.defaultOptions.draw);
        expect((c.started, c.outcome), (false, Outcome.playing));
        expect(_buttons(c), (false, false, false));
      },
    );

    test('picks random uint32 deal numbers by default', () {
      final seeds = [
        for (var i = 0; i < 20; i++) SessionController(_rules).seed,
      ];
      expect(seeds, everyElement(inInclusiveRange(0, 0xFFFFFFFF)));
      // 20 equal draws out of 2^32 would mean the source isn't random at all.
      expect(seeds.toSet().length, greaterThan(1));
      final c = SessionController(_rules);
      expect(_rules.hash(c.state), _startHash(c.seed));
    });
  });

  group('play', () {
    test('plays a group, returns its step states and notifies once', () {
      final c = _klondike();
      final notified = _notifications(c);
      final steps = c.play([_draw, _draw, _draw])!;
      expect(steps, hasLength(3));
      expect([for (final s in steps) s.piles[wastePile].length], [1, 2, 3]);
      expect(c.state, same(steps.last));
      expect(notified(), 1);
      expect((c.started, c.outcome), (true, Outcome.playing));
      expect(_buttons(c), (true, false, true));
    });

    test('a refused group changes nothing and notifies nobody', () {
      final c = _klondike();
      final notified = _notifications(c);
      final before = c.state;
      expect(c.play([]), isNull);
      expect(c.play([_recycle]), isNull);
      // All or nothing: the legal draw before the refused recycle isn't kept either.
      expect(c.play([_draw, _recycle]), isNull);
      expect(c.state, same(before));
      expect(notified(), 0);
      expect(c.started, isFalse);
      expect(_buttons(c), (false, false, false));
    });
  });

  group('undo and redo', () {
    test('step a group at a time, each notifying once', () {
      final c = _klondike();
      final start = c.state;
      final notified = _notifications(c);
      c.play([_draw]);
      final one = c.state;
      c.play([_draw, _draw]);
      final two = c.state;
      expect(notified(), 2);

      expect(c.undo(), isTrue);
      expect(c.state, same(one));
      expect(notified(), 3);
      expect(_buttons(c), (true, true, true));
      expect(c.undo(), isTrue);
      expect(c.state, same(start));
      expect(notified(), 4);
      expect(_buttons(c), (false, true, false));
      expect(c.started, isTrue, reason: 'undo keeps started');

      expect(c.redo(), isTrue);
      expect(c.state, same(one));
      expect(notified(), 5);
      expect(c.redo(), isTrue);
      expect(c.state, same(two));
      expect(notified(), 6);
      expect(_buttons(c), (true, false, true));
    });

    test('are refused without notifying when there is nothing to step to', () {
      final c = _klondike();
      final notified = _notifications(c);
      expect((c.undo(), c.redo()), (false, false));
      c.play([_draw]);
      expect(c.redo(), isFalse);
      c.undo();
      expect(c.undo(), isFalse);
      expect(notified(), 2);
    });

    test('a new group clears what redo could restore', () {
      final c = _klondike()
        ..play([_draw])
        ..undo()
        ..play([_draw, _draw]);
      expect(_buttons(c), (true, false, true));
      expect(c.redo(), isFalse);
    });
  });

  group('restart', () {
    test(
      'goes back to the deal, keeps started, clears redo, notifies once',
      () {
        final c = _klondike();
        final start = c.state;
        c
          ..play([_draw])
          ..play([_draw])
          ..undo();
        final notified = _notifications(c);
        expect(c.restart(), isTrue);
        expect(c.state, same(start));
        expect(notified(), 1);
        expect((c.started, c.seed), (true, 4711));
        expect(_buttons(c), (false, false, false));
      },
    );

    test('with only redo left, it is refused and keeps redo', () {
      final c = _klondike()
        ..play([_draw])
        ..undo();
      final notified = _notifications(c);
      expect(c.canRestart, isFalse);
      expect(c.restart(), isFalse);
      expect((c.canRedo, notified()), (true, 0));
    });

    test(
      'is refused without notifying when the board is already at the deal',
      () {
        final c = _klondike();
        final notified = _notifications(c);
        expect(c.restart(), isFalse, reason: 'fresh game');
        c
          ..play([_draw])
          ..restart();
        expect(c.restart(), isFalse, reason: 'just restarted');
        expect(notified(), 2);
      },
    );
  });

  group('new game', () {
    test('deals the next seed fresh and notifies once', () {
      final c = _klondike()
        ..play([_draw])
        ..play([_draw])
        ..undo();
      final notified = _notifications(c);
      c.newGame();
      expect(notified(), 1);
      expect(c.seed, 42);
      expect(_rules.hash(c.state), _startHash(42));
      expect(c.state.draw, _rules.defaultOptions.draw);
      expect((c.started, c.outcome), (false, Outcome.playing));
      expect(_buttons(c), (false, false, false));
    });

    test('re-deals a fresh game too', () {
      final c = _klondike()..newGame();
      expect((c.seed, c.started), (42, false));
      expect(_rules.hash(c.state), _startHash(42));
    });
  });

  group('a finished game', () {
    test('takes no move, undo or restart, notifies nobody, and only a new game leaves it', () {
      final seeds = [5, 6].iterator;
      final c = SessionController(
        const _ThreeMoves(),
        newSeed: () => (seeds..moveNext()).current,
      );
      c.play([1]);
      final notified = _notifications(c);
      expect(c.play([1, 1]), [2, 3]);
      expect((c.state, c.outcome, notified()), (3, Outcome.won, 1));
      expect(_buttons(c), (false, false, false));

      expect(c.play([1]), isNull);
      expect((c.undo(), c.redo(), c.restart()), (false, false, false));
      expect((c.state, notified()), (3, 1));
      expect(c.started, isTrue);

      c.newGame();
      expect((c.seed, c.state, c.outcome), (6, 0, Outcome.playing));
      expect((c.started, notified()), (false, 2));
    });
  });
}

/// A game won in three moves, for what would need a whole won Klondike game: the state counts
/// the moves played, and the only move is 1. Never lost.
final class _ThreeMoves implements Rules<int, int, int, int> {
  const _ThreeMoves();

  @override
  String get id => 'three';

  @override
  int get rulesVersion => 1;

  @override
  int get defaultOptions => 0;

  @override
  Object? encodeOptions(int o) => o;

  @override
  int decodeOptions(Object? json) =>
      json is int ? json : throw const FormatException('options');

  @override
  String statsKey(int o) => 'all';

  @override
  int deal(int o, int seed) => seed;

  @override
  Object? encodeDeal(int d) => d;

  @override
  int decodeDeal(Object? json) =>
      json is int ? json : throw const FormatException('deal');

  @override
  int start(int o, int deal) => 0;

  @override
  int encodeMove(int m) => m;

  @override
  int? decodeMove(int code) => code == 1 ? 1 : null;

  @override
  bool isLegal(int s, int m) => m == 1 && s < 3;

  @override
  int apply(int s, int m) => s + 1;

  @override
  Outcome outcome(int s) => s == 3 ? Outcome.won : Outcome.playing;

  @override
  int hash(int s) => s;
}
