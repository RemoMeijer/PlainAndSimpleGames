import 'dart:convert';

import 'package:plainsimplegames_core/games/klondike/options.dart';
import 'package:plainsimplegames_core/games/klondike/rules.dart';
import 'package:test/test.dart';

const _rules = KlondikeRules();
const _draw1 = KlondikeOptions(draw: DrawCount.one);
const _draw3 = KlondikeOptions(draw: DrawCount.three);

void main() {
  // Frozen forever: the id names save files and stats, and saves record the rules version.
  test('id and rulesVersion', () {
    expect(_rules.id, 'klondike');
    expect(_rules.rulesVersion, 1);
  });

  test('draw counts are 1 and 3, and the default is 1 (C1)', () {
    expect(DrawCount.values.map((d) => d.cards), [1, 3]);
    expect(_rules.defaultOptions.draw, DrawCount.one);
    expect(_draw1.draw.cards, 1);
    expect(_draw3.draw.cards, 3);
  });

  group('encodeOptions', () {
    test('gives exactly {"draw": 1} or {"draw": 3}', () {
      expect(_rules.encodeOptions(_draw1), {'draw': 1});
      expect(_rules.encodeOptions(_draw3), {'draw': 3});
      expect(jsonEncode(_rules.encodeOptions(_draw1)), '{"draw":1}');
      expect(jsonEncode(_rules.encodeOptions(_draw3)), '{"draw":3}');
    });
  });

  group('decodeOptions', () {
    test('reads both valid values', () {
      expect(_rules.decodeOptions({'draw': 1}).draw, DrawCount.one);
      expect(_rules.decodeOptions({'draw': 3}).draw, DrawCount.three);
    });

    test('reads decoded JSON', () {
      expect(
        _rules.decodeOptions(jsonDecode('{"draw": 3}')).draw,
        DrawCount.three,
      );
      expect(
        _rules.decodeOptions(jsonDecode('{"draw":1}')).draw,
        DrawCount.one,
      );
    });

    test('round trips through JSON text', () {
      for (final options in [_draw1, _draw3]) {
        final text = jsonEncode(_rules.encodeOptions(options));
        expect(_rules.decodeOptions(jsonDecode(text)).draw, options.draw);
      }
    });

    final bad = <String, Object?>{
      'null': null,
      'an int': 1,
      'a string': 'draw1',
      'a list': [1],
      'a bool': true,
      'an empty map': <String, Object?>{},
      'draw 0': {'draw': 0},
      'draw 2': {'draw': 2},
      'draw -1': {'draw': -1},
      'draw 13': {'draw': 13},
      'draw "1"': {'draw': '1'},
      'draw "3"': {'draw': '3'},
      'draw 3.0': {'draw': 3.0},
      'draw null': {'draw': null},
      'draw true': {'draw': true},
      'draw [1]': {
        'draw': [1],
      },
      'an extra key': {'draw': 1, 'scoring': 'none'},
      'an extra key with a null value': {'draw': 3, 'passes': null},
      'a missing draw key': {'cards': 1},
      'a key in another case': {'Draw': 1},
      'a non-string key': {1: 1},
    };
    for (final MapEntry(key: what, value: json) in bad.entries) {
      test('throws FormatException for $what', () {
        expect(() => _rules.decodeOptions(json), throwsFormatException);
      });
    }

    test('refuses a decoded JSON number with a fraction', () {
      expect(
        () => _rules.decodeOptions(jsonDecode('{"draw": 1.0}')),
        throwsFormatException,
      );
    });
  });

  // Frozen forever: stats are counted under these keys.
  test('statsKey', () {
    expect(_rules.statsKey(_draw1), 'draw1');
    expect(_rules.statsKey(_draw3), 'draw3');
  });
}
