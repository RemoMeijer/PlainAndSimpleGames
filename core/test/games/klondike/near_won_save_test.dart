import 'dart:convert';
import 'dart:io';

import 'package:plainsimplegames_core/engine/rules.dart';
import 'package:plainsimplegames_core/engine/save_codec.dart';
import 'package:plainsimplegames_core/engine/session.dart';
import 'package:plainsimplegames_core/games/klondike/options.dart';
import 'package:test/test.dart';

import '../../engine/klondike_games.dart';
import 'fixtures.dart';

const _file = 'test/golden/klondike/near_won_save.json';
const _elapsedMs = 754000;
final _codec = SaveCodec(rules);

/// [winnable] with draw 1 (the winning helpers only exist for draw 1): 50 groups of one move,
/// then 24 moves as one group, the way auto-complete plays them. One move, the last put-up of
/// the king of spades, is left.
Map<String, Object?> _built() {
  final session = Session(
    rules: rules,
    options: const KlondikeOptions(draw: DrawCount.one),
    seed: 0,
    deal: winnable,
  );
  final line = winningLine.sublist(0, winningLine.length - 1);
  for (final m in line.take(50)) {
    expect(session.play([m]), isNotNull);
  }
  expect(session.play(line.sublist(50)), isNotNull);
  return _codec.encode(session, elapsedMs: _elapsedMs);
}

void main() {
  final text = File(_file).readAsStringSync();

  test(
    'the frozen file is what the code builds, so a change to the deal or the '
    'move encoding shows up here',
    () {
      expect(jsonDecode(text), _built(), reason: frozenSaveFailure);
      expect(text, '${jsonEncode(_built())}\n', reason: frozenSaveFailure);
    },
  );

  test('the save loads, is still playing, and one move wins', () {
    final loaded = _codec.decode(jsonDecode(text));
    expect(loaded, isNotNull, reason: frozenSaveFailure);
    final session = loaded!.session;
    expect(loaded.elapsedMs, _elapsedMs);
    expect(session.options.draw, DrawCount.one);
    expect(rules.outcome(session.state), Outcome.playing);

    // The only winning move: the king of spades from the waste (pile 1) to the spade
    // foundation (pile 5).
    final winning = move(1, 5);
    var winners = 0;
    for (final m in legalMoves(session.state)) {
      final probe = _codec.decode(jsonDecode(text))!.session;
      expect(probe.play([m]), isNotNull);
      if (rules.outcome(probe.state) == Outcome.won) {
        expect(m, winning);
        winners++;
      }
    }
    expect(winners, 1);

    expect(session.play([winning]), isNotNull);
    expect(rules.outcome(session.state), Outcome.won);
  });

  test('re-saving the loaded game gives the same JSON', () {
    final loaded = _codec.decode(jsonDecode(text))!;
    expect(
      _codec.encode(loaded.session, elapsedMs: loaded.elapsedMs),
      jsonDecode(text),
    );
  });
}
