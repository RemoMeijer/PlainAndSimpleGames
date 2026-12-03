import 'package:flutter_test/flutter_test.dart';
import 'package:plainsimplegames/games/klondike/deals.dart';
import 'package:plainsimplegames_core/games/klondike/options.dart';
import 'package:plainsimplegames_core/games/klondike/winnable.dart';

void main() {
  const one = KlondikeOptions(draw: DrawCount.one);
  const three = KlondikeOptions(draw: DrawCount.three);

  test('a new game gets the next winnable deal after the previous one', () {
    final first = klondikeNewSeed(one, 100);
    expect(first, winnableSeed(DrawCount.one, 101));
    expect(klondikeNewSeed(one, first), greaterThan(first));
  });

  test('the draw count picks the part of the table', () {
    expect(klondikeNewSeed(three, 100), winnableSeed(DrawCount.three, 101));
    expect(klondikeNewSeed(three, 100), greaterThanOrEqualTo(winnableRange));
  });

  test('without a previous game, a random winnable deal', () {
    final seeds = {for (var i = 0; i < 20; i++) klondikeNewSeed(one, null)};
    for (final seed in seeds) {
      expect(winnableSeed(DrawCount.one, seed), seed);
    }
    expect(seeds.length, greaterThan(1));
  });
}
