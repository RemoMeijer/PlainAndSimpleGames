import 'dart:convert';

import 'package:plainsimplegames_core/games/mines/options.dart';
import 'package:test/test.dart';

import 'fixtures.dart';

MinesOptions _options(
  int width,
  int height,
  int mines, {
  bool noGuess = true,
}) =>
    MinesOptions(width: width, height: height, mines: mines, noGuess: noGuess);

void main() {
  // Frozen forever: the id names save files and stats.
  test('id, rulesVersion and default options', () {
    expect(rules.id, 'mines');
    expect(rules.rulesVersion, 1);
    expect(rules.encodeOptions(rules.defaultOptions), {
      'width': 9,
      'height': 9,
      'mines': 10,
      'noGuess': true,
    });
  });

  test('encodes exactly four keys and round trips through JSON text', () {
    expect(
      jsonEncode(rules.encodeOptions(_options(30, 16, 99, noGuess: false))),
      '{"width":30,"height":16,"mines":99,"noGuess":false}',
    );
    for (final o in [
      _options(9, 9, 10),
      _options(5, 5, 1, noGuess: false),
      _options(5, 5, 6),
      _options(40, 40, 400),
      _options(7, 33, 12, noGuess: false),
    ]) {
      final back = rules.decodeOptions(
        jsonDecode(jsonEncode(rules.encodeOptions(o))),
      );
      expect(rules.encodeOptions(back), rules.encodeOptions(o));
    }
  });

  final good = {'width': 9, 'height': 9, 'mines': 10, 'noGuess': true};
  final bad = <String, Object?>{
    'null': null,
    'a list': [9, 9, 10, true],
    'an empty map': <String, Object?>{},
    'a missing key': {'width': 9, 'height': 9, 'mines': 10},
    'an extra key': {...good, 'seed': 1},
    'width 4': {...good, 'width': 4},
    'width 41': {...good, 'width': 41},
    'height 4': {...good, 'height': 4},
    'height 41': {...good, 'height': 41},
    'no mines': {...good, 'mines': 0},
    'negative mines': {...good, 'mines': -1},
    'mines over 25 %': {...good, 'mines': 21},
    '7 mines on 5 × 5': {...good, 'width': 5, 'height': 5, 'mines': 7},
    'a string width': {...good, 'width': '9'},
    'a double width': {...good, 'width': 9.0},
    'an int noGuess': {...good, 'noGuess': 1},
    'a null noGuess': {...good, 'noGuess': null},
  };
  for (final MapEntry(:key, :value) in bad.entries) {
    test('decodeOptions refuses $key', () {
      expect(() => rules.decodeOptions(value), throwsFormatException);
    });
  }

  test(
    'stats keys: the preset whose size and mines match, otherwise custom',
    () {
      expect(rules.statsKey(_options(9, 9, 10)), 'easy');
      expect(rules.statsKey(_options(16, 16, 40)), 'medium');
      expect(rules.statsKey(_options(30, 16, 99)), 'hard');
      expect(rules.statsKey(_options(30, 24, 150)), 'expert');
      expect(rules.statsKey(_options(9, 9, 10, noGuess: false)), 'easy');
      expect(rules.statsKey(_options(16, 30, 99)), 'custom');
      expect(rules.statsKey(_options(9, 9, 11)), 'custom');
      expect(rules.statsKey(_options(5, 5, 3)), 'custom');
    },
  );
}
