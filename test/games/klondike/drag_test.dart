import 'package:flutter_test/flutter_test.dart';
import 'package:plainsimplegames/games/klondike/card_motion.dart';
import 'package:plainsimplegames/platform/sound.dart';
import 'package:plainsimplegames_core/games/klondike/state.dart';

import '../../platform/fake_sound.dart';
import 'harness.dart';

// The deals used here, by seed (draw 1):
// - 1: A♠ tops pile 6 and may go up onto the spades foundation (pile 5); Q♥ (pile 10) fits
//   on K♠ (pile 9).
// - 6: 3♦ (pile 9, on a face-down card) fits on 4♠ (pile 6); 7♥ (pile 7) fits nowhere.

const _ms = Duration(milliseconds: 1);

/// Presses [card] where a tap would and drags it past the touch slop, then on until its top
/// left would lie at [to]. The finger is still down.
Future<TestGesture> _pickUp(WidgetTester tester, int card, Offset to) async {
  final rect = shownRect(tester, card);
  final grip = rect.topCenter + Offset(0, rect.height * 0.05);
  final gesture = await tester.startGesture(grip);
  await gesture.moveBy(const Offset(0, 30));
  await tester.pump();
  await gesture.moveTo(grip + (to - rect.topLeft));
  await tester.pump();
  return gesture;
}

/// [_pickUp], then lets go.
Future<void> _drag(WidgetTester tester, int card, Offset to) async {
  final gesture = await _pickUp(tester, card, to);
  await gesture.up();
  await tester.pump();
}

/// Where a card dropped on [pile] of [state] goes: a little below the pile's top card, or on
/// its slot.
Offset _onto(WidgetTester tester, KlondikeState state, int pile) {
  final places = boardLayout(tester, state);
  final cards = state.piles[pile];
  if (cards.isEmpty) return places.slots[pile].topLeft;
  final top = places.cards[cards.last]!;
  return top.topLeft + Offset(0, top.height * 0.3);
}

/// One sheet point on the board as shown.
double _point(WidgetTester tester) => shownRect(tester, card('Ac')).width / 48;

void main() {
  group('a drag onto a pile', () {
    testWidgets('plays the explicit move from where the card was let go', (
      tester,
    ) async {
      final sound = FakeSound();
      final c = await pumpScreen(tester, sound: sound);
      final start = c.state;
      sound.played.clear();
      final to = _onto(tester, start, 6);
      final gesture = await _pickUp(tester, card('3d'), to);

      // Held up under the finger, above everything, and nothing played yet.
      final held = shownRect(tester, card('3d'));
      expect(held.left, moreOrLessEquals(to.dx, epsilon: 1e-6));
      expect(held.top, lessThan(to.dy));
      expect(c.state, same(start));
      await gesture.up();
      await tester.pump();

      expect(rules.hash(c.state), rules.hash(played(start, [move(9, 6)])));
      expect(c.state.moves, 1);
      expect(sound.played, [SoundEffect.place, SoundEffect.flip]);
      // It sets off from where it was dropped, not from its old place.
      expect(shownRect(tester, card('3d')), rectMoreOrLessEquals(held));
      await tester.pump(_ms * 60);
      final way = shownRect(tester, card('3d'));
      final end = layoutRect(tester, c.state, card('3d'));
      expect(way.top, inExclusiveRange(held.top, end.top));
      await tester.pumpAndSettle();
      expectAllInPlace(tester, c.state);
      expect(find.text('1 MOVE'), findsOneWidget);
    });

    testWidgets('onto a foundation', (tester) async {
      final c = await pumpScreen(tester, seeds: [1]);
      final start = c.state;
      await _drag(tester, card('As'), _onto(tester, start, 5));
      await tester.pumpAndSettle();
      expect(rules.hash(c.state), rules.hash(played(start, [move(6, 5)])));
      expectAllInPlace(tester, c.state);
    });

    testWidgets('that ends the game plays the finish after it', (tester) async {
      final c = await pumpScreen(tester, rules: TestRules(startState: nearWon));
      await _drag(tester, card('Qd'), _onto(tester, nearWon, 3));
      expect(c.outcome.name, 'won');
      expect(c.state.moves, 8, reason: 'the drop and the seven of the finish');
      await tester.pumpAndSettle();
    });
  });

  group('a drop that plays no move', () {
    testWidgets('slides back with the "can\'t" sound when illegal', (
      tester,
    ) async {
      final sound = FakeSound();
      final c = await pumpScreen(tester, sound: sound);
      final start = c.state;
      var notified = 0;
      c.addListener(() => notified++);
      sound.played.clear();
      final rest = shownRect(tester, card('7h'));
      await _drag(tester, card('7h'), _onto(tester, start, 6));

      expect(sound.played, [SoundEffect.cant]);
      await tester.pump(_ms * 60);
      final way = shownRect(tester, card('7h'));
      expect(way.left, lessThan(rest.left), reason: 'on its way back');
      await tester.pumpAndSettle();
      expectAllInPlace(tester, start);
      expect(c.state, same(start));
      expect(notified, 0);
      expect(c.started, isFalse);
    });

    testWidgets('slides back when let go over no pile', (tester) async {
      final sound = FakeSound();
      final c = await pumpScreen(tester, sound: sound);
      final start = c.state;
      sound.played.clear();
      final rest = shownRect(tester, card('7h'));
      await _drag(tester, card('7h'), Offset(rest.left, 560));
      expect(sound.played, [SoundEffect.cant]);
      await tester.pump(_ms * 60);
      expect(shownRect(tester, card('7h')).top, greaterThan(rest.top));
      await tester.pumpAndSettle();
      expectAllInPlace(tester, start);
      expect(c.state, same(start));
    });

    testWidgets('with reduced motion jumps back at once, with the sound', (
      tester,
    ) async {
      final sound = FakeSound();
      final c = await pumpScreen(tester, sound: sound, reduceMotion: true);
      final start = c.state;
      sound.played.clear();
      await _drag(tester, card('7h'), _onto(tester, start, 6));
      expectAllInPlace(tester, start);
      expect(c.state, same(start));
      expect(sound.played, [SoundEffect.cant]);
    });

    testWidgets('slides back silently when let go over its own pile', (
      tester,
    ) async {
      final sound = FakeSound();
      final c = await pumpScreen(tester, sound: sound);
      final start = c.state;
      sound.played.clear();
      final rest = shownRect(tester, card('7h'));
      await _drag(tester, card('7h'), rest.topLeft + const Offset(4, 40));
      await tester.pumpAndSettle();
      expectAllInPlace(tester, start);
      expect(c.state, same(start));
      expect(sound.played, isEmpty);
    });

    testWidgets('slides back silently when the system cancels the drag', (
      tester,
    ) async {
      final sound = FakeSound();
      final c = await pumpScreen(tester, sound: sound);
      final start = c.state;
      sound.played.clear();
      final gesture = await _pickUp(
        tester,
        card('7h'),
        _onto(tester, start, 6),
      );
      await gesture.cancel();
      await tester.pumpAndSettle();
      expectAllInPlace(tester, start);
      expect(c.state, same(start));
      expect(sound.played, isEmpty);
    });
  });

  testWidgets('a run moves together and lands as one move', (tester) async {
    final start = board(
      piles: {0: 'Ac', 6: 'Ts', 7: '5d 9h 8c 7d'},
      down: {7: 1},
    );
    final c = await pumpScreen(tester, rules: TestRules(startState: start));
    final run = [card('9h'), card('8c'), card('7d')];
    final rests = [for (final card in run) shownRect(tester, card)];
    final to = _onto(tester, start, 6);
    final gesture = await _pickUp(tester, run.first, to);
    final moved = to - rests.first.topLeft;
    for (final (i, card) in run.indexed) {
      expect(
        shownRect(tester, card).topLeft,
        offsetMoreOrLessEquals(
          rests[i].topLeft + moved - const Offset(0, 8) * _point(tester),
          epsilon: 1e-6,
        ),
        reason: 'card $i is held with the run',
      );
    }
    await gesture.up();
    await tester.pumpAndSettle();
    expect(rules.hash(c.state), rules.hash(played(start, [move(7, 6, 3)])));
    expect(c.state.moves, 1);
    expectAllInPlace(tester, c.state);
  });

  testWidgets('a second finger covering the held card leaves drags working', (
    tester,
  ) async {
    final c = await pumpScreen(tester);
    await tapSlot(tester, c.state, stockPile);
    await tester.pumpAndSettle();
    final drawn = c.state;
    final gesture = await _pickUp(tester, card('Ts'), _onto(tester, drawn, 7));
    // The stock's next card covers the held T♠, whose drag then never ends.
    await tapSlot(tester, drawn, stockPile);
    await tester.pumpAndSettle();
    await gesture.up();
    await tester.pumpAndSettle();
    final covered = c.state;
    expect(covered.piles[wastePile].last, card('Jc'));

    await _drag(tester, card('3d'), _onto(tester, covered, 6));
    await tester.pumpAndSettle();
    expect(rules.hash(c.state), rules.hash(played(covered, [move(9, 6)])));
  });

  testWidgets('a press that moves less than the touch slop is a tap', (
    tester,
  ) async {
    final c = await pumpScreen(tester, seeds: [1]);
    final start = c.state;
    final rect = shownRect(tester, card('Qh'));
    final gesture = await tester.startGesture(
      rect.topCenter + Offset(0, rect.height * 0.05),
    );
    await gesture.moveBy(const Offset(6, 6));
    await gesture.up();
    await tester.pumpAndSettle();
    expect(rules.hash(c.state), rules.hash(played(start, [move(10, 9)])));
  });

  testWidgets('face-down cards and the stock cannot be picked up', (
    tester,
  ) async {
    final sound = FakeSound();
    final c = await pumpScreen(tester, sound: sound);
    final start = c.state;
    sound.played.clear();
    final down = start.piles[9].first;
    final stock = start.piles[stockPile].last;
    for (final card in [down, stock]) {
      final rest = shownRect(tester, card);
      final gesture = await _pickUp(tester, card, _onto(tester, start, 7));
      expect(shownRect(tester, card), rest);
      await gesture.up();
      await tester.pumpAndSettle();
      expect(shownRect(tester, card), rest);
    }
    expect(c.state, same(start));
    expect(sound.played, isEmpty);
  });

  testWidgets('during a step first shows where it ends, then acts on that', (
    tester,
  ) async {
    final c = await pumpScreen(tester, seeds: [1]);
    await tapCard(tester, card('Qh'));
    await tester.pump();
    await tester.pump(LegStyle.move.length ~/ 2);
    final stepEnd = c.state;
    await _drag(tester, card('As'), _onto(tester, stepEnd, 5));
    expect(rules.hash(c.state), rules.hash(played(stepEnd, [move(6, 5)])));
    await tester.pumpAndSettle();
    expectAllInPlace(tester, c.state);
  });
}
