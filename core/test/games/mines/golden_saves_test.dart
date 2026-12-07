import 'dart:convert';
import 'dart:io';

import 'package:plainsimplegames_core/engine/rules.dart';
import 'package:plainsimplegames_core/engine/save_codec.dart';
import 'package:test/test.dart';

import 'fixtures.dart';

const _frozen =
    'a frozen save no longer loads or no longer matches: the save format, deal or move '
    'encoding changed. Never edit a golden. If the change is intended, bump rulesVersion, '
    'keep this golden and change its test to expect a clean refusal (or a migration), and '
    'add new goldens for the new version (docs/ARCHITECTURE.md §10)';

/// Saves written once with the real `SaveCodec` and never edited. Each fact below was read off
/// the game when the file was made.
const _goldens = [
  (
    file: 'fresh_save',
    hash: 367170181,
    dealt: false,
    groups: 0,
    opened: 0,
    flags: 0,
    exploded: -1,
    outcome: Outcome.playing,
  ),
  (
    file: 'mid_game_save',
    hash: 3205861673,
    dealt: true,
    groups: 3,
    opened: 53,
    flags: 1,
    exploded: -1,
    outcome: Outcome.playing,
  ),
  (
    file: 'won_save',
    hash: 676038423,
    dealt: true,
    groups: 17,
    opened: 71,
    flags: 0,
    exploded: -1,
    outcome: Outcome.won,
  ),
  (
    file: 'lost_save',
    hash: 1110182252,
    dealt: true,
    groups: 2,
    opened: 26,
    flags: 0,
    exploded: 5,
    outcome: Outcome.lost,
  ),
];

void main() {
  final codec = SaveCodec(rules);

  for (final g in _goldens) {
    group('golden ${g.file}', () {
      final json = jsonDecode(
        File('test/golden/mines/${g.file}.json').readAsStringSync(),
      );

      test('loads with the state it was saved with', () {
        final loaded = codec.decode(json);
        expect(loaded, isNotNull, reason: _frozen);
        final s = loaded!.session.state;
        expect(rules.hash(s), g.hash, reason: _frozen);
        expect(
          (s.dealt, s.opened, s.flags, s.exploded),
          (g.dealt, g.opened, g.flags, g.exploded),
          reason: _frozen,
        );
        expect(loaded.session.groups.length, g.groups, reason: _frozen);
        expect(rules.outcome(s), g.outcome, reason: _frozen);
      });

      test('re-saving the loaded game gives the same JSON', () {
        final loaded = codec.decode(json)!;
        expect(
          codec.encode(loaded.session, elapsedMs: loaded.elapsedMs),
          json,
          reason: _frozen,
        );
      });
    });
  }
}
