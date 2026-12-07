import 'dart:convert';

import 'package:plainsimplegames_core/engine/rules.dart';
import 'package:plainsimplegames_core/games/mines/deal.dart';
import 'package:plainsimplegames_core/games/mines/options.dart';
import 'package:test/test.dart';

import 'fixtures.dart';

const _easy = MinesOptions(width: 9, height: 9, mines: 10, noGuess: true);
const _small = MinesOptions(width: 5, height: 5, mines: 2, noGuess: false);

void main() {
  test('deal gives the empty deal for any seed, saved as []', () {
    for (final seed in [0, 1, 42, 0xFFFFFFFF]) {
      final deal = rules.deal(_easy, seed);
      expect(deal.mines, isEmpty);
      expect(jsonEncode(rules.encodeDeal(deal)), '[]');
    }
  });

  test('decodeDeal reads strictly increasing cells 0–1599 and round trips', () {
    for (final mines in [
      <int>[],
      [0],
      [3, 17, 40],
      [0, 1598, 1599],
    ]) {
      final deal = rules.decodeDeal(jsonDecode(jsonEncode(mines)));
      expect(deal.mines, mines);
      expect(rules.encodeDeal(deal), mines);
    }
    expect(() => rules.decodeDeal([1]).mines.add(2), throwsUnsupportedError);
  });

  final bad = <String, Object?>{
    'null': null,
    'an int': 3,
    'a map': {'mines': <int>[]},
    'a repeat': [1, 1],
    'a decrease': [2, 1],
    'a negative cell': [-1, 2],
    'cell 1600': [1600],
    'a double': [1.0],
    'a string': ['1'],
    'a null': [null],
  };
  for (final MapEntry(:key, :value) in bad.entries) {
    test('decodeDeal refuses $key', () {
      expect(() => rules.decodeDeal(value), throwsFormatException);
    });
  }

  test('start on the empty deal: a closed, undealt board', () {
    final s = rules.start(_easy, MinesDeal.empty);
    expect((s.width, s.height, s.mines, s.dealt), (9, 9, 10, false));
    expect((s.opened, s.flags, s.exploded), (0, 0, -1));
    expect(s.cells, List.filled(81, 0));
    expect(rules.outcome(s), Outcome.playing);
  });

  test('start counts every cell\'s neighbouring mines', () {
    final s = rules.start(_small, rules.decodeDeal([0, 6]));
    expect(s.dealt, isTrue);
    // Mines carry bit 4 on top of their own count.
    expect(s.cells.sublist(0, 15), [
      0x11, 2, 1, 0, 0, //
      2, 0x11, 1, 0, 0,
      1, 1, 1, 0, 0,
    ]);
    expect(s.cells.sublist(15), everyElement(0));
  });

  test('start refuses a deal that does not fit the options', () {
    for (final mines in [
      [3], // too few
      [1, 2, 3], // too many
      [3, 25], // off the 5 × 5 board
    ]) {
      expect(
        () => rules.start(_small, rules.decodeDeal(mines)),
        throwsFormatException,
        reason: '$mines',
      );
    }
  });
}
