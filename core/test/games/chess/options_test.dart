import 'package:plainsimplegames_core/games/chess/options.dart';
import 'package:test/test.dart';

import 'fixtures.dart';

void main() {
  test('defaults: against the bot, level 3, as White (C1–C3)', () {
    expect(rules.encodeOptions(rules.defaultOptions), {
      'opponent': 'bot',
      'level': 3,
      'side': 'white',
    });
  });

  test('every option round trips through its JSON', () {
    for (final opponent in ChessOpponent.values) {
      for (var level = minLevel; level <= maxLevel; level++) {
        for (final side in ChessSidePick.values) {
          final o = ChessOptions(opponent: opponent, level: level, side: side);
          final json = rules.encodeOptions(o);
          expect(json, {
            'opponent': opponent.name,
            'level': level,
            'side': side.name,
          });
          final back = rules.decodeOptions(json);
          expect(
            (back.opponent, back.level, back.side),
            (opponent, level, side),
          );
        }
      }
    }
  });

  test('decodeOptions throws FormatException for anything else', () {
    const good = {'opponent': 'bot', 'level': 3, 'side': 'white'};
    for (final json in <Object?>[
      null,
      'bot',
      <String, Object?>{},
      {...good, 'extra': 1},
      {'opponent': 'bot', 'level': 3},
      {...good, 'opponent': 'human'},
      {...good, 'opponent': 'Bot'},
      {...good, 'level': 0},
      {...good, 'level': 11},
      {...good, 'level': 3.0},
      {...good, 'level': '3'},
      {...good, 'side': 'red'},
      {...good, 'side': null},
    ]) {
      expect(
        () => rules.decodeOptions(json),
        throwsFormatException,
        reason: '$json',
      );
    }
  });

  test('stats keys: level1 … level10 against the bot', () {
    for (var level = minLevel; level <= maxLevel; level++) {
      for (final side in ChessSidePick.values) {
        expect(
          rules.statsKey(
            ChessOptions(opponent: ChessOpponent.bot, level: level, side: side),
          ),
          'level$level',
        );
      }
    }
    expect(rules.statsKey(twoPlayers), isNull);
  });
}
