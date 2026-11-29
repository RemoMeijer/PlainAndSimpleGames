import 'package:plainsimplegames_core/engine/rules.dart';
import 'package:plainsimplegames_core/games/klondike/move.dart';
import 'package:plainsimplegames_core/games/klondike/options.dart';
import 'package:plainsimplegames_core/games/klondike/state.dart';
import 'package:test/test.dart';

import 'fixtures.dart';

const _draw = KlondikeMove.draw();
const _recycle = KlondikeMove.recycle();

/// One row of a legality table: in [state], is [move] legal?
typedef _Case = (KlondikeState state, KlondikeMove move, bool legal);

void _table(Map<String, _Case> cases) {
  for (final MapEntry(key: what, value: (state, move, legal))
      in cases.entries) {
    test('$what: ${legal ? 'legal' : 'illegal'}', () {
      expect(rules.isLegal(state, move), legal);
    });
  }
}

/// Clubs, diamonds and hearts complete; spades up to the queen; the king of spades alone in
/// pile 6. One move from a win.
final _nearlyWon = board(
  piles: {
    2: suitRun('c'),
    3: suitRun('d'),
    4: suitRun('h'),
    5: 'As 2s 3s 4s 5s 6s 7s 8s 9s Ts Js Qs',
    6: 'Ks',
  },
);

void main() {
  group('draw', () {
    _table({
      'a card in the stock': (board(piles: {0: '5h 6h'}), _draw, true),
      'draw 3 with one card left': (
        board(piles: {0: '5h'}, draw: DrawCount.three),
        _draw,
        true,
      ),
      'an empty stock': (board(piles: {1: '5h 6h'}), _draw, false),
      'empty stock and waste': (board(), _draw, false),
    });
  });

  group('recycle', () {
    _table({
      'empty stock, cards in the waste': (
        board(piles: {1: '5h 6h'}),
        _recycle,
        true,
      ),
      'an empty waste': (board(piles: {6: 'Kh'}), _recycle, false),
      'cards left in the stock': (
        board(piles: {0: '5h', 1: '6h'}),
        _recycle,
        false,
      ),
      'cards in the stock, empty waste': (
        board(piles: {0: '5h'}),
        _recycle,
        false,
      ),
    });
  });

  group('onto a foundation', () {
    _table({
      'an ace onto its empty foundation': (
        board(piles: {1: '5h Ac'}),
        move(1, 2),
        true,
      ),
      'an ace onto another suit\'s empty foundation': (
        board(piles: {1: 'Ac'}),
        move(1, 3),
        false,
      ),
      'the ace of spades onto pile 5': (
        board(piles: {6: 'As'}),
        move(6, 5),
        true,
      ),
      'the ace of spades onto pile 2': (
        board(piles: {6: 'As'}),
        move(6, 2),
        false,
      ),
      'the next rank of the suit': (
        board(piles: {1: '2c', 2: 'Ac'}),
        move(1, 2),
        true,
      ),
      'a rank skipped': (board(piles: {1: '3c', 2: 'Ac'}), move(1, 2), false),
      // Only a hand-built state has this card twice; in play it is already up. The rule is
      // still "rank equals the foundation's length", not "at most".
      'a rank the foundation already holds': (
        board(piles: {1: '2c', 2: 'Ac 2c 3c'}),
        move(1, 2),
        false,
      ),
      'a two onto an empty foundation': (
        board(piles: {1: '2c'}),
        move(1, 2),
        false,
      ),
      'the right rank of another suit': (
        board(piles: {1: '2d', 2: 'Ac'}),
        move(1, 2),
        false,
      ),
      'a column\'s top card': (
        board(piles: {6: '9s Ah'}, down: {6: 1}),
        move(6, 4),
        true,
      ),
      'the king that completes a suit': (
        board(piles: {7: 'Kh', 4: 'Ah 2h 3h 4h 5h 6h 7h 8h 9h Th Jh Qh'}),
        move(7, 4),
        true,
      ),
      'from an empty waste': (board(piles: {6: 'Ac'}), move(1, 2), false),
      'from an empty column': (board(piles: {1: 'Ac'}), move(6, 2), false),
    });
  });

  group('onto a column', () {
    _table({
      'a king onto an empty column': (
        board(piles: {1: 'Kh'}),
        move(1, 6),
        true,
      ),
      'a queen onto an empty column': (
        board(piles: {1: 'Qh'}),
        move(1, 6),
        false,
      ),
      'a run led by a king onto an empty column': (
        board(piles: {7: '3c Kh Qs'}, down: {7: 1}),
        move(7, 6, 2),
        true,
      ),
      'a run led by a queen onto an empty column': (
        board(piles: {7: '3c Qs Jh'}, down: {7: 1}),
        move(7, 6, 2),
        false,
      ),
      'a whole column led by a king onto another empty one': (
        board(piles: {7: 'Kh Qs'}),
        move(7, 12, 2),
        true,
      ),
      'red 6 onto black 7': (
        board(piles: {1: '6h', 6: '7s'}),
        move(1, 6),
        true,
      ),
      'black 6 onto red 7': (
        board(piles: {1: '6c', 6: '7d'}),
        move(1, 6),
        true,
      ),
      'black 6 onto black 7 (wrong colour)': (
        board(piles: {1: '6c', 6: '7s'}),
        move(1, 6),
        false,
      ),
      'red 6 onto red 7 (wrong colour)': (
        board(piles: {1: '6h', 6: '7d'}),
        move(1, 6),
        false,
      ),
      'red 5 onto black 7 (wrong rank)': (
        board(piles: {1: '5h', 6: '7s'}),
        move(1, 6),
        false,
      ),
      'red 8 onto black 7 (rank above)': (
        board(piles: {1: '8h', 6: '7s'}),
        move(1, 6),
        false,
      ),
      'red 7 onto black 7 (same rank)': (
        board(piles: {1: '7h', 6: '7s'}),
        move(1, 6),
        false,
      ),
      'a king onto a non-empty column': (
        board(piles: {1: 'Kh', 6: '2s'}),
        move(1, 6),
        false,
      ),
      'only the waste\'s top card counts (it fits)': (
        board(piles: {1: '6c 6h', 6: '7s'}),
        move(1, 6),
        true,
      ),
      'only the waste\'s top card counts (it doesn\'t fit)': (
        board(piles: {1: '6h 6c', 6: '7s'}),
        move(1, 6),
        false,
      ),
      'all face-up cards of a column': (
        board(piles: {7: '2c 9d 8s 7h', 6: 'Tc'}, down: {7: 1}),
        move(7, 6, 3),
        true,
      ),
      'part of a run: its bottom card fits': (
        board(piles: {7: '9d 8s 7h', 6: '9h'}),
        move(7, 6, 2),
        true,
      ),
      'part of a run: its bottom card doesn\'t fit': (
        board(piles: {7: '9d 8s 7h', 6: 'Tc'}),
        move(7, 6, 2),
        false,
      ),
      'a face-down card that would fit': (
        board(piles: {7: '9d 8s 7h', 6: 'Tc'}, down: {7: 1}),
        move(7, 6, 3),
        false,
      ),
      'a face-down king onto an empty column': (
        board(piles: {7: 'Kh Qs'}, down: {7: 1}),
        move(7, 6, 2),
        false,
      ),
      'more cards than the column holds': (
        board(piles: {7: '8s 7h', 6: 'Tc'}),
        move(7, 6, 3),
        false,
      ),
      'a whole suit, king to ace, onto an empty column': (
        board(piles: {7: 'Ks Qh Jc Td 9s 8h 7c 6d 5s 4h 3c 2d Ad'}),
        move(7, 6, 13),
        true,
      ),
    });
  });

  group('from a foundation onto a column (C9)', () {
    const hearts = 'Ah 2h 3h 4h 5h';
    _table({
      'the top card onto the other colour': (
        board(piles: {4: hearts, 6: '6s'}),
        move(4, 6),
        true,
      ),
      'the top card onto the same colour': (
        board(piles: {4: hearts, 6: '6d'}),
        move(4, 6),
        false,
      ),
      'the top card onto the wrong rank': (
        board(piles: {4: hearts, 6: '7s'}),
        move(4, 6),
        false,
      ),
      'a non-king onto an empty column': (
        board(piles: {4: hearts}),
        move(4, 6),
        false,
      ),
      'a king onto an empty column': (
        board(piles: {2: suitRun('c')}),
        move(2, 6),
        true,
      ),
      'from an empty foundation': (board(piles: {6: '6s'}), move(4, 6), false),
    });
  });

  // Each of these moves would be legal by the card rules alone, so only the structure check of
  // sheet §5 makes them illegal. Invalid fields must not reach an index either: no throw.
  group('structurally invalid moves are illegal and never throw', () {
    final fitsWaste = board(piles: {1: '6h', 8: '7s'});
    _table({
      'from the stock': (board(piles: {0: 'Kh'}), move(0, 6), false),
      'two cards from the waste': (
        board(piles: {1: 'Ks Qh'}),
        move(1, 6, 2),
        false,
      ),
      'onto the waste': (board(piles: {6: '6h', 1: '7s'}), move(6, 1), false),
      'onto the stock': (board(piles: {6: '6h', 0: '7s'}), move(6, 0), false),
      'two cards from a foundation': (
        board(piles: {4: 'Ah 2h 3h 4h 5h 6h', 6: '6s'}),
        move(4, 6, 2),
        false,
      ),
      'two cards onto a foundation': (
        board(piles: {6: 'Ah 2h'}),
        move(6, 4, 2),
        false,
      ),
      'foundation → foundation': (board(piles: {2: 'Ad'}), move(2, 3), false),
      'from == to': (board(piles: {6: '5h 6s'}), move(6, 6, 2), false),
      'count 0': (board(piles: {7: '8s', 6: '9h'}), move(7, 6, 0), false),
      'count 14': (
        board(piles: {7: 'Ks Qh Jc Td 9s 8h 7c 6d 5s 4h 3c 2d Ad Ah'}),
        move(7, 6, 14),
        false,
      ),
      'from 13': (board(piles: {6: '9h'}), move(13, 6), false),
      'to 15': (board(piles: {6: 'Kh'}), move(6, 15), false),
      'kind 3': (fitsWaste, cast(3), false),
      'kind 3 with the fields of a legal move': (
        fitsWaste,
        cast(1540 | 3),
        false,
      ),
      'a draw with another bit set': (
        board(piles: {0: '5h'}),
        cast(1 | 1 << 2),
        false,
      ),
      'a recycle with another bit set': (
        board(piles: {1: '5h'}),
        cast(2 | 8 << 6),
        false,
      ),
      'a legal move with bit 14 set': (fitsWaste, cast(1540 | 1 << 14), false),
      'a legal move\'s bits in a negative int': (
        fitsWaste,
        cast(1540 | -1 << 14),
        false,
      ),
      '-1': (fitsWaste, cast(-1), false),
      'the smallest int': (fitsWaste, cast(-1 << 63), false),
      'the largest int': (fitsWaste, cast((1 << 63) - 1), false),
    });

    test('the waste → pile 8 above is legal with its real code', () {
      expect(rules.isLegal(fitsWaste, cast(1540)), isTrue);
    });
  });

  group('winning', () {
    test('one move from a win: playing, and the last king may go up', () {
      expect(rules.outcome(_nearlyWon), Outcome.playing);
      expect(rules.isLegal(_nearlyWon, move(6, 5)), isTrue);
      expect(rules.isLegal(_nearlyWon, move(6, 7)), isTrue);
    });

    test('the last card wins, and then nothing is legal', () {
      final won = rules.apply(_nearlyWon, move(6, 5));
      expect(rules.outcome(won), Outcome.won);
      expect(won.piles[5], cards(suitRun('s')));
      expect(won.moves, 1);
      // Without the win rule a king could go back down onto an empty column.
      expect(legalMoves(won), isEmpty);
      for (var code = -8; code < (1 << 14) + 8; code++) {
        expect(rules.isLegal(won, cast(code)), isFalse, reason: '$code');
      }
    });

    test('a win needs all four foundations full', () {
      for (var suit = 0; suit < 4; suit++) {
        final piles = {
          for (final (i, s) in 'cdhs'.split('').indexed) 2 + i: suitRun(s),
        };
        final kingOf = 'cdhs'[suit];
        piles[2 + suit] = piles[2 + suit]!.replaceFirst(' K$kingOf', '');
        piles[6] = 'K$kingOf';
        final state = board(piles: piles);
        expect(rules.outcome(state), Outcome.playing, reason: 'suit $suit');
        expect(rules.isLegal(state, move(6, 2 + suit)), isTrue);
      }
    });

    test('a stuck game is still playing, never lost (sheet §9)', () {
      final stuck = board(piles: {6: '2c', 7: '2d'});
      expect(legalMoves(stuck), isEmpty);
      expect(rules.outcome(stuck), Outcome.playing);
      expect(rules.outcome(board()), Outcome.playing);
    });
  });
}
