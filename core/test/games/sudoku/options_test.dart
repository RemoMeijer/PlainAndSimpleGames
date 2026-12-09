import 'dart:convert';

import 'package:plainsimplegames_core/games/sudoku/bank.dart';
import 'package:plainsimplegames_core/games/sudoku/options.dart';
import 'package:test/test.dart';

import 'fixtures.dart';

void main() {
  // Frozen forever: the id names save files and stats.
  test('id, rulesVersion and default options', () {
    expect(rules.id, 'sudoku');
    expect(rules.rulesVersion, 1);
    expect(rules.encodeOptions(rules.defaultOptions), {'level': 'easy'});
  });

  test('options JSON and stats keys are exactly the level names', () {
    for (final (level, name) in [
      (BankLevel.easy, 'easy'),
      (BankLevel.medium, 'medium'),
      (BankLevel.hard, 'hard'),
    ]) {
      final o = SudokuOptions(level: level);
      expect(jsonEncode(rules.encodeOptions(o)), '{"level":"$name"}');
      expect(rules.decodeOptions(jsonDecode('{"level":"$name"}')).level, level);
      expect(rules.statsKey(o), name);
    }
  });

  test('anything else is a FormatException', () {
    for (final json in <Object?>[
      null,
      'easy',
      1,
      <Object?>[],
      <String, Object?>{},
      {'level': 'Easy'},
      {'level': 'expert'},
      {'level': 0},
      {'level': null},
      {'level': 'easy', 'extra': 1},
      {'Level': 'easy'},
    ]) {
      expect(
        () => rules.decodeOptions(json),
        throwsFormatException,
        reason: '$json',
      );
    }
  });
}
