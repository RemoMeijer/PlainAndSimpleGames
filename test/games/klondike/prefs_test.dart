import 'package:flutter_test/flutter_test.dart';
import 'package:plainsimplegames/games/klondike/prefs.dart';

void main() {
  test('the deck lies at the right by default', () {
    expect(const KlondikePrefs().deck, DeckSide.right);
    expect(klondikePrefs.defaults.deck, DeckSide.right);
    expect(klondikePrefs.gameId, 'klondike');
  });

  test('stored as {"deck": side}, and read back', () {
    for (final deck in DeckSide.values) {
      final json = klondikePrefs.encode(KlondikePrefs(deck: deck));
      expect(json, {'deck': deck.name});
      expect(klondikePrefs.decode(json).deck, deck);
    }
  });

  test('anything else reads as the default, and never throws', () {
    for (final json in [
      null,
      7,
      'left',
      <Object?>[],
      <String, Object?>{},
      {'deck': 'middle'},
      {'deck': 1},
      {'side': 'left'},
    ]) {
      expect(klondikePrefs.decode(json).deck, DeckSide.right, reason: '$json');
    }
  });
}
