import 'package:flutter_test/flutter_test.dart';
import 'package:plainsimplegames/games/klondike/input.dart';
import 'package:plainsimplegames_core/games/klondike/state.dart';

import 'harness.dart';

void main() {
  test('locate finds a card by pile and index, or nothing', () {
    final s = board(piles: {0: 'Kd', 6: '9c 8h', 9: '5s'});
    expect(locate(s, card('8h')), (pile: 6, index: 1));
    expect(locate(s, card('Kd')), (pile: stockPile, index: 0));
    expect(locate(s, card('Ac')), isNull);
  });

  group('isTappable', () {
    test('a column: only its face-up cards', () {
      final s = board(piles: {6: 'Kd Qc Jh 9s'}, down: {6: 2});
      expect(
        [for (var i = 0; i < 4; i++) isTappable(s, 6, i)],
        [false, false, true, true],
      );
    });

    test('the stock, the waste and a foundation: only the top card', () {
      final s = board(piles: {0: '2d 3d', 1: '4c 5c 6c', 2: 'Ac 2c', 3: 'Ad'});
      expect([isTappable(s, 0, 0), isTappable(s, 0, 1)], [false, true]);
      expect(
        [for (var i = 0; i < 3; i++) isTappable(s, 1, i)],
        [false, false, true],
      );
      expect([isTappable(s, 2, 0), isTappable(s, 2, 1)], [false, true]);
      expect(isTappable(s, 3, 0), isTrue);
    });

    test('no card that is not there', () {
      final s = board(piles: {6: 'Kd'});
      expect(isTappable(s, 6, 1), isFalse);
      expect(isTappable(s, 6, -1), isFalse);
      expect(isTappable(s, 7, 0), isFalse);
    });

    test('nothing once the game is won', () {
      final won = played(nearWon, [
        move(6, 3),
        move(7, 2),
        move(8, 5),
        move(7, 3),
        move(9, 4),
        move(6, 2),
        move(8, 4),
        move(9, 5),
      ]);
      expect(rules.outcome(won).name, 'won');
      for (var pile = 0; pile < pileCount; pile++) {
        for (var i = 0; i < won.piles[pile].length; i++) {
          expect(isTappable(won, pile, i), isFalse);
        }
      }
      expect(isEmptyStockTappable(won), isFalse);
    });
  });

  test('the empty stock takes a tap only when the waste can turn over', () {
    expect(isEmptyStockTappable(board(piles: {1: '5c'})), isTrue);
    expect(isEmptyStockTappable(board(piles: {6: 'Kd'})), isFalse);
    expect(isEmptyStockTappable(board(piles: {0: '4c', 1: '5c'})), isFalse);
  });

  group('tapGroup', () {
    test('is only the best move: a card that could go up stays put', () {
      // The 2♥ goes onto the 3♠ and uncovers the A♦; the A♦ and the 2♦ stay where they are.
      final s = board(piles: {1: '2d', 6: 'Ad 2h', 7: '3s'});
      expect(tapGroup(s, 6, 1), [move(6, 7)]);
    });

    test(
      'is followed by the finish once every card is up, ending in a win',
      () {
        // Q♦ goes up; then the lowest column tops follow, ties by pile order: the queens, then
        // the kings.
        final group = tapGroup(nearWon, 6, 1)!;
        expect(group, [
          move(6, 3),
          move(7, 2),
          move(8, 5),
          move(9, 4),
          move(6, 2),
          move(7, 3),
          move(8, 4),
          move(9, 5),
        ]);
        final won = played(nearWon, group);
        expect(rules.outcome(won).name, 'won');
        expect(
          won.moves,
          8,
          reason: 'every card the finish sends up counts (C11)',
        );
      },
    );

    test('draws from the stock or turns the waste over', () {
      expect(tapGroup(board(piles: {0: '9c', 6: 'Kd'}), stockPile, 0), [
        rules.decodeMove(1),
      ]);
      expect(tapGroup(board(piles: {1: '9c', 6: 'Kd'}), stockPile, 0), [
        rules.decodeMove(2),
      ]);
    });

    test('is null when the card has no legal move', () {
      expect(tapGroup(board(piles: {6: '9c', 7: '5d'}), 6, 0), isNull);
      expect(tapGroup(board(piles: {6: 'Kd'}), stockPile, 0), isNull);
    });
  });
}
