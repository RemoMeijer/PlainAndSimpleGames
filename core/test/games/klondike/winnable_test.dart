import 'package:plainsimplegames_core/games/klondike/options.dart';
import 'package:plainsimplegames_core/games/klondike/winnable.dart';
import 'package:test/test.dart';

/// Every marked seed of [draw]'s part, by walking from one to the next as new games do.
List<int> _walk(DrawCount draw) {
  final first = winnableSeed(draw, 0);
  final seeds = [first];
  for (
    var s = winnableSeed(draw, first + 1);
    s != first;
    s = winnableSeed(draw, s + 1)
  ) {
    seeds.add(s);
  }
  return seeds;
}

void main() {
  test(
    'a seed comes from its draw count\'s part of the table, for any start',
    () {
      for (final position in [
        0,
        1,
        12345,
        32767,
        32768,
        1 << 31,
        (1 << 32) - 1,
      ]) {
        final one = winnableSeed(DrawCount.one, position);
        final three = winnableSeed(DrawCount.three, position);
        expect(one, inInclusiveRange(0, winnableRange - 1));
        expect(three, inInclusiveRange(winnableRange, 2 * winnableRange - 1));
        // A marked seed is its own answer: the walk starts at or after the position.
        expect(winnableSeed(DrawCount.one, one), one);
        expect(winnableSeed(DrawCount.three, three), three);
      }
    },
  );

  test('a walk round a part meets its deals in order, each once', () {
    for (final draw in DrawCount.values) {
      final seeds = _walk(draw);
      expect(
        seeds,
        [...seeds]..sort(),
        reason: '$draw: in order, so none twice',
      );
      // Guards against an empty, garbled or shifted table: the search won 81 % of the draw-1
      // deals and 75 % of the draw-3 ones; random bits would give about 50 %.
      expect(seeds.length, greaterThan(winnableRange * 0.6), reason: '$draw');
    }
  });

  test('switching draw counts goes on from the same place, so neither part repeats', () {
    // The previous game's seed is from the other part: its place in the range carries over.
    var seed = winnableSeed(DrawCount.three, 20000);
    final ones = <int>[];
    final threes = [seed];
    for (var game = 0; game < 40; game++) {
      final draw = game % 3 == 0 ? DrawCount.one : DrawCount.three;
      seed = winnableSeed(draw, seed + 1);
      (draw == DrawCount.one ? ones : threes).add(seed);
    }
    expect(
      ones.first,
      greaterThan(20000),
      reason: 'not back to the start of draw one',
    );
    for (final part in [ones, threes]) {
      expect(part, [...part]..sort());
      expect(part.toSet(), hasLength(part.length));
    }
  });
}
