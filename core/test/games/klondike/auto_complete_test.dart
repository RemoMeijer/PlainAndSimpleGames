import 'package:plainsimplegames_core/engine/rules.dart';
import 'package:plainsimplegames_core/games/klondike/auto.dart';
import 'package:plainsimplegames_core/games/klondike/move.dart';
import 'package:plainsimplegames_core/games/klondike/state.dart';
import 'package:test/test.dart';

import 'fixtures.dart';

/// Four alternating runs king → ace, one per column 6–9, with every foundation empty: the
/// whole deck still to go up.
final _fullRuns = board(
  piles: {
    6: 'Ks Qh Js Th 9s 8h 7s 6h 5s 4h 3s 2h As',
    7: 'Kh Qs Jh Ts 9h 8s 7h 6s 5h 4s 3h 2s Ah',
    8: 'Kc Qd Jc Td 9c 8d 7c 6d 5c 4d 3c 2d Ac',
    9: 'Kd Qc Jd Tc 9d 8c 7d 6c 5d 4c 3d 2c Ad',
  },
);

/// Plays [moves] on [s], checking each is legal first.
KlondikeState _play(KlondikeState s, List<KlondikeMove> moves) {
  for (final m in moves) {
    expect(rules.isLegal(s, m), isTrue, reason: '$m on the board so far');
    s = rules.apply(s, m);
  }
  return s;
}

void main() {
  group('canAutoComplete', () {
    test('holds when stock and waste are empty and every card is face up', () {
      expect(canAutoComplete(_fullRuns), isTrue);
    });

    test('not while the stock or the waste has a card', () {
      for (final pile in [stockPile, wastePile]) {
        final s = board(piles: {pile: 'Ks', 6: 'Ah'});
        expect(canAutoComplete(s), isFalse);
        expect(autoComplete(s), isEmpty);
      }
    });

    test('not while a card is face down', () {
      final s = board(piles: {6: 'Ks Ah'}, down: {6: 1});
      expect(canAutoComplete(s), isFalse);
      expect(autoComplete(s), isEmpty);
    });

    test('not once the game is won', () {
      final won = board(
        piles: {
          2: suitRun('c'),
          3: suitRun('d'),
          4: suitRun('h'),
          5: suitRun('s'),
        },
      );
      expect(canAutoComplete(won), isFalse);
      expect(autoComplete(won), isEmpty);
    });
  });

  group('autoComplete', () {
    test('lowest rank first, ties by pile order, ending in a win', () {
      // The suit of each column's card of even and of odd rank, columns 6 → 9.
      const suits = [
        ['s', 'h'],
        ['h', 's'],
        ['c', 'd'],
        ['d', 'c'],
      ];
      final moves = autoComplete(_fullRuns);
      expect(moves, [
        for (var rank = 0; rank < 13; rank++)
          for (var column = 0; column < 4; column++)
            move(6 + column, 2 + 'cdhs'.indexOf(suits[column][rank % 2])),
      ]);
      expect(rules.outcome(_play(_fullRuns, moves)), Outcome.won);
    });

    test('a lower card in a later column goes before a higher one', () {
      final s = board(
        piles: {
          2: 'Ac 2c 3c 4c',
          3: suitRun('d'),
          4: 'Ah 2h 3h 4h 5h 6h 7h 8h 9h Th Jh Qh',
          5: suitRun('s'),
          6: 'Kh',
          8: 'Kc Qc Jc Tc 9c 8c 7c 6c 5c',
        },
      );
      final moves = autoComplete(s);
      expect(moves, [
        for (var i = 0; i < 8; i++) move(8, 2),
        move(6, 4),
        move(8, 2),
      ]);
      expect(rules.outcome(_play(s, moves)), Outcome.won);
    });

    test('finishes a game whose last card lies in a column', () {
      // Like the golden near_won_save.json, but the king of spades was played from the waste into an
      // empty column instead of onto its foundation.
      final s = board(
        piles: {
          2: suitRun('c'),
          3: suitRun('d'),
          4: suitRun('h'),
          5: 'As 2s 3s 4s 5s 6s 7s 8s 9s Ts Js Qs',
          12: 'Ks',
        },
      );
      expect(autoComplete(s), [move(12, 5)]);
    });

    test('leaves its input unchanged', () {
      final before = snapshot(_fullRuns);
      autoComplete(_fullRuns);
      expect(snapshot(_fullRuns), before);
    });
  });
}
