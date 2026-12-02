import 'package:plainsimplegames_core/games/klondike/events.dart';
import 'package:plainsimplegames_core/games/klondike/move.dart';
import 'package:plainsimplegames_core/games/klondike/options.dart';
import 'package:plainsimplegames_core/games/klondike/state.dart';
import 'package:test/test.dart';

import 'fixtures.dart';

/// The events of [m] played on [s], checking that the move is legal and that neither state
/// changes.
List<KlondikeEvent> _events(KlondikeState s, KlondikeMove m) {
  expect(rules.isLegal(s, m), isTrue, reason: '$m');
  final after = rules.apply(s, m);
  final before = [snapshot(s), snapshot(after)];
  final result = events(s, m, after);
  expect([snapshot(s), snapshot(after)], before);
  return result;
}

void main() {
  test('a column move names its bottom card, both piles and the count', () {
    final s = board(piles: {6: 'Ks Qh Jc', 7: 'Kc'});
    expect(_events(s, move(6, 7, 2)), [
      KlondikeEvent.moved(card('Qh'), 6, 7, 2),
    ]);
  });

  test('a move that leaves only face-down cards flips the new top', () {
    final s = board(piles: {6: '9s 5d Qh', 7: 'Ks'}, down: {6: 2});
    expect(_events(s, move(6, 7)), [
      KlondikeEvent.moved(card('Qh'), 6, 7, 1),
      KlondikeEvent.flipped(card('5d')),
    ]);
  });

  test('a card onto its foundation, also with a flip', () {
    final s = board(piles: {2: 'Ac', 6: '9s 2c'}, down: {6: 1});
    expect(_events(s, move(6, 2)), [
      KlondikeEvent.toFoundation(card('2c')),
      KlondikeEvent.flipped(card('9s')),
    ]);
    expect(_events(board(piles: {1: 'Ah'}), move(1, 4)), [
      KlondikeEvent.toFoundation(card('Ah')),
    ]);
  });

  test('a card back from its foundation is a plain move', () {
    final s = board(piles: {2: 'Ac 2c 3c', 6: '4h'});
    expect(_events(s, move(2, 6)), [KlondikeEvent.moved(card('3c'), 2, 6, 1)]);
  });

  test('a waste card onto a column', () {
    final s = board(piles: {1: '2c 9h', 6: 'Ts'}, fan: 2);
    expect(_events(s, move(1, 6)), [KlondikeEvent.moved(card('9h'), 1, 6, 1)]);
  });

  test('draw counts the cards drawn', () {
    expect(_events(board(piles: {0: 'Ac 2c 3c'}), const KlondikeMove.draw()), [
      const KlondikeEvent.drew(1),
    ]);
    for (final (stock, drawn) in [('Ac 2c 3c 4c', 3), ('Ac 2c', 2)]) {
      final s = board(piles: {0: stock}, draw: DrawCount.three);
      expect(_events(s, const KlondikeMove.draw()), [
        KlondikeEvent.drew(drawn),
      ]);
    }
  });

  test('recycle', () {
    expect(_events(board(piles: {1: 'Ac 2c'}), const KlondikeMove.recycle()), [
      const KlondikeEvent.recycled(),
    ]);
  });

  test('the move that fills the last foundation also wins', () {
    final s = board(
      piles: {
        2: suitRun('c'),
        3: suitRun('d'),
        4: suitRun('h'),
        5: 'As 2s 3s 4s 5s 6s 7s 8s 9s Ts Js Qs',
        1: 'Ks',
      },
    );
    expect(_events(s, move(1, 5)), [
      KlondikeEvent.toFoundation(card('Ks')),
      const KlondikeEvent.won(),
    ]);
    final notYet = board(piles: {2: 'Ac', 6: '2c', 7: 'Kd'});
    expect(_events(notYet, move(6, 2)), [
      KlondikeEvent.toFoundation(card('2c')),
    ]);
  });

  test('events of another kind or pile are not equal', () {
    expect(
      const KlondikeEvent.moved(1, 6, 7, 1),
      isNot(const KlondikeEvent.moved(1, 6, 8, 1)),
    );
    expect(
      const KlondikeEvent.flipped(5),
      isNot(const KlondikeEvent.toFoundation(5)),
    );
  });
}
