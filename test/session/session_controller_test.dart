import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plainsimplegames/session/session_controller.dart';
import 'package:plainsimplegames_core/engine/rules.dart';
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

const _rules = KlondikeRules();
const _draw = KlondikeMove.draw();
const _recycle = KlondikeMove.recycle();

/// A Klondike controller whose games are dealt from [seeds], in order.
_Klondike _klondike([List<int> seeds = const [4711, 42]]) {
  final next = seeds.iterator;
  return SessionController(
    _rules,
    newSeed: (_, _) => (next..moveNext()).current,
  );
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

void main() {
  // The controller follows the app lifecycle through the widgets binding.
  TestWidgetsFlutterBinding.ensureInitialized();

  group('a new controller', () {
    test(
      'deals a fresh game from the seed source, with the default options',
      () {
        final c = _klondike();
        expect(c.seed, 4711);
        expect(_rules.hash(c.state), _startHash(4711));
        expect(c.state.draw, _rules.defaultOptions.draw);
        expect((c.started, c.outcome), (false, Outcome.playing));
        expect(c.canUndo, isFalse);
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
      expect(c.canUndo, isTrue);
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
      expect(c.canUndo, isFalse);
    });
  });

  group('undo', () {
    test('steps back a group at a time, each notifying once', () {
      final c = _klondike();
      final start = c.state;
      final notified = _notifications(c);
      c.play([_draw]);
      final one = c.state;
      c.play([_draw, _draw]);
      expect(notified(), 2);

      expect(c.undo(), isTrue);
      expect(c.state, same(one));
      expect(notified(), 3);
      expect(c.canUndo, isTrue);
      expect(c.undo(), isTrue);
      expect(c.state, same(start));
      expect(notified(), 4);
      expect(c.canUndo, isFalse);
      expect(c.started, isTrue, reason: 'undo keeps started');
    });

    test('is refused without notifying when there is nothing to take back', () {
      final c = _klondike();
      final notified = _notifications(c);
      expect(c.undo(), isFalse);
      c.play([_draw]);
      c.undo();
      expect(c.undo(), isFalse);
      expect(notified(), 2);
    });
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
      expect(c.canUndo, isFalse);
    });

    test('re-deals a fresh game too', () {
      final c = _klondike()..newGame();
      expect((c.seed, c.started), (42, false));
      expect(_rules.hash(c.state), _startHash(42));
    });
  });

  test('shows the deal and the groups played, as undo leaves them', () {
    final c = _klondike()
      ..play([_draw])
      ..play([_draw, _draw]);
    final options = _rules.defaultOptions;
    expect(
      _rules.encodeDeal(c.deal),
      _rules.encodeDeal(_rules.deal(options, 4711)),
    );
    expect(c.groups, [
      [_draw],
      [_draw, _draw],
    ]);
    c.undo();
    expect(c.groups, [
      [_draw],
    ]);
    c.newGame();
    expect(c.groups, isEmpty);
    expect(
      _rules.encodeDeal(c.deal),
      _rules.encodeDeal(_rules.deal(options, 42)),
    );
  });

  group('a finished game', () {
    test(
      'takes no move or undo, notifies nobody, and only a new game leaves it',
      () {
        final seeds = [5, 6].iterator;
        final c = SessionController(
          const ThreeMoves(),
          newSeed: (_, _) => (seeds..moveNext()).current,
        );
        c.play([1]);
        final notified = _notifications(c);
        expect(c.play([1, 1]), [2, 3]);
        expect((c.state, c.outcome, notified()), (3, Outcome.won, 1));
        expect(c.canUndo, isFalse);

        expect(c.play([1]), isNull);
        expect(c.undo(), isFalse);
        expect((c.state, notified()), (3, 1));
        expect(c.started, isTrue);

        c.newGame();
        expect((c.seed, c.state, c.outcome), (6, 0, Outcome.playing));
        expect((c.started, notified()), (false, 2));
      },
    );
  });
}
