import 'dart:convert';
import 'dart:io';

import 'package:plainsimplegames_core/engine/rules.dart';
import 'package:plainsimplegames_core/games/klondike/auto.dart';
import 'package:plainsimplegames_core/games/klondike/move.dart';
import 'package:plainsimplegames_core/games/klondike/options.dart';
import 'package:plainsimplegames_core/games/klondike/rules.dart';
import 'package:plainsimplegames_core/games/klondike/winnable.dart';
import 'package:test/test.dart';

const _why =
    'the rules or the deal changed and the winnable table no longer matches: regenerate the '
    'table with tool/winnable_deals.dart and bump rulesVersion (docs/ARCHITECTURE.md §10)';

/// Solutions found once by `tool/winnable_deals.dart --solve` and never edited; the game ends
/// with the automatic finish, as the tool's search does.
void main() {
  const rules = KlondikeRules();
  final entries = jsonDecode(
    File('test/golden/klondike/winnable_solutions.json').readAsStringSync(),
  ) as List;

  for (final entry in entries.cast<Map<String, dynamic>>()) {
    final seed = entry['seed'] as int;
    final draw = entry['draw'] == 1 ? DrawCount.one : DrawCount.three;
    test('seed $seed (draw ${draw.cards}) is marked and its solution wins', () {
      expect(winnableSeed(draw, seed), seed, reason: 'not marked: $_why');
      final options = KlondikeOptions(draw: draw);
      var state = rules.start(options, rules.deal(options, seed));
      for (final code in (entry['moves'] as List).cast<int>()) {
        final move = KlondikeMove.decode(code);
        expect(move, isNotNull, reason: _why);
        expect(
          rules.isLegal(state, move!),
          isTrue,
          reason: 'illegal move: $_why',
        );
        state = rules.apply(state, move);
      }
      for (final finish in autoComplete(state)) {
        state = rules.apply(state, finish);
      }
      expect(rules.outcome(state), Outcome.won, reason: _why);
    });
  }
}
