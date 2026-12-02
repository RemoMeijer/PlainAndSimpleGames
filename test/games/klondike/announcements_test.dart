import 'package:flutter_test/flutter_test.dart';
import 'package:plainsimplegames/games/klondike/announcements.dart';
import 'package:plainsimplegames/games/klondike/input.dart';
import 'package:plainsimplegames/l10n/app_localizations_en.dart';
import 'package:plainsimplegames_core/games/klondike/move.dart';
import 'package:plainsimplegames_core/games/klondike/options.dart';
import 'package:plainsimplegames_core/games/klondike/state.dart';

import 'harness.dart';

final _l10n = AppLocalizationsEn();

/// What a player's [group] from [before] reads as.
String _say(KlondikeState before, List<KlondikeMove> group) {
  final steps = <KlondikeState>[];
  for (final m in group) {
    steps.add(rules.apply(steps.isEmpty ? before : steps.last, m));
  }
  return announceGroup(_l10n, before, group, steps);
}

void main() {
  group('announceGroup', () {
    test('a card onto another, and a run onto another', () {
      final one = board(piles: {6: '8s', 7: '7h'});
      expect(_say(one, [move(7, 6)]), 'seven of hearts onto eight of spades');
      final two = board(piles: {6: '9s', 7: '8h 7c'});
      expect(
        _say(two, [move(7, 6, 2)]),
        'eight of hearts and the card on it onto nine of spades',
      );
      final three = board(piles: {6: 'Ts', 7: '9h 8c 7h'});
      expect(
        _say(three, [move(7, 6, 3)]),
        'nine of hearts and the 2 cards on it onto ten of spades',
      );
    });

    test('a king to an empty column turns up the card under it', () {
      final state = board(piles: {7: '2c Kh'}, down: {7: 1});
      expect(
        _say(state, [move(7, 8)]),
        'king of hearts to an empty column. Turned up: two of clubs',
      );
    });

    test('a card to its foundation; a card back from it reads as moved', () {
      final up = board(piles: {6: 'Ac'});
      expect(_say(up, [move(6, 2)]), 'ace of clubs to the foundation');
      final back = board(piles: {2: 'Ac 2c', 6: '3d'});
      expect(_say(back, [move(2, 6)]), 'two of clubs onto three of diamonds');
    });

    test('a draw names the top card of the waste; so does draw 3', () {
      final one = board(piles: {0: 'Ac 2c 3c'});
      expect(_say(one, [const KlondikeMove.draw()]), 'Drew three of clubs');
      final three = dealt(6, DrawCount.three);
      final after = rules.apply(three, const KlondikeMove.draw());
      expect(after.piles[stockPile].length, three.piles[stockPile].length - 3);
      final top = _say(three, [const KlondikeMove.draw()]);
      expect(top, startsWith('Drew '));
      expect(top, isNot(contains('.')));
      expect(top, endsWith(_cardName(after.piles[wastePile].last)));
    });

    test('a recycle turns the waste over', () {
      final state = board(piles: {1: 'Ac 2c'});
      expect(
        _say(state, [const KlondikeMove.recycle()]),
        'Waste back to the stock',
      );
    });

    test('the finish is not read card by card: the move, then the win', () {
      final group = tapGroup(nearWon, 6, 1)!;
      expect(group.length, 8);
      expect(
        _say(nearWon, group),
        'queen of diamonds to the foundation. You won',
      );
    });

    test('a last card with no finish after it wins', () {
      final group = tapGroup(nearWon, 6, 1)!;
      final almost = played(nearWon, group.sublist(0, group.length - 1));
      expect(
        _say(almost, [group.last]),
        endsWith('to the foundation. You won'),
      );
    });
  });
}

String _cardName(int card) {
  final ranks =
      'ace two three four five six seven eight nine ten jack queen king'.split(
        ' ',
      );
  final suits = ['clubs', 'diamonds', 'hearts', 'spades'];
  return '${ranks[card % 13]} of ${suits[card ~/ 13]}';
}
