import 'dart:convert';
import 'dart:io';

import 'package:plainsimplegames_core/engine/rng.dart';
import 'package:plainsimplegames_core/engine/rules.dart';
import 'package:plainsimplegames_core/engine/save_codec.dart';
import 'package:plainsimplegames_core/engine/session.dart';
import 'package:plainsimplegames_core/games/sudoku/bank.dart';
import 'package:plainsimplegames_core/games/sudoku/grid.dart';
import 'package:plainsimplegames_core/games/sudoku/move.dart';
import 'package:plainsimplegames_core/games/sudoku/options.dart';
import 'package:test/test.dart';

import 'fixtures.dart';

const _frozen =
    'a frozen save no longer loads or no longer matches: the save format, deal or move '
    'encoding changed. Never edit a golden. If the change is intended, bump rulesVersion, '
    'keep this golden and change its test to expect a clean refusal (or a migration), and '
    'add new goldens for the new version (docs/ARCHITECTURE.md §10)';

/// Saves written once with the real `SaveCodec` and never edited. Each fact below was read off
/// the game when the file was made. [notes] is every cell that has notes, with its marks.
const _goldens = [
  (
    file: 'mid_game_save',
    hash: 3893993930,
    groups: 11,
    filled: 27,
    // Mark 8 in cell 2 (its other mark went with the put in cell 0), mark 9 in cell 3.
    notes: <int, int>{2: 1 << 7, 3: 1 << 8},
    clash: false,
    outcome: Outcome.playing,
  ),
  (
    file: 'full_with_clash_save',
    hash: 1392634183,
    groups: 46,
    filled: 81,
    notes: <int, int>{},
    clash: true,
    outcome: Outcome.playing,
  ),
  (
    file: 'won_save',
    hash: 2844849700,
    groups: 46,
    filled: 81,
    notes: <int, int>{},
    clash: false,
    outcome: Outcome.won,
  ),
];

void main() {
  final codec = SaveCodec(rules);

  for (final g in _goldens) {
    group('golden ${g.file}', () {
      final json = jsonDecode(
        File('test/golden/sudoku/${g.file}.json').readAsStringSync(),
      );

      test('loads with the state it was saved with', () {
        final loaded = codec.decode(json);
        expect(loaded, isNotNull, reason: _frozen);
        final s = loaded!.session.state;
        expect(rules.hash(s), g.hash, reason: _frozen);
        expect(loaded.session.groups.length, g.groups, reason: _frozen);
        expect(
          s.cells.where((n) => n != 0),
          hasLength(g.filled),
          reason: _frozen,
        );
        expect(
          {
            for (var c = 0; c < cellCount; c++)
              if (s.notes[c] != 0) c: s.notes[c],
          },
          g.notes,
          reason: _frozen,
        );
        expect(
          Iterable<int>.generate(cellCount).any((c) => clashes(s.cells, c)),
          g.clash,
          reason: _frozen,
        );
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

  test('replay: play, save, load gives the same game', () {
    const options = SudokuOptions(level: BankLevel.hard);
    final session = Session(
      rules: rules,
      options: options,
      seed: 77,
      deal: rules.deal(options, 77),
    );
    // Random legal moves of every kind, clashes included, with a few undos between them.
    final rng = Rng(1);
    for (var i = 0; i < 300; i++) {
      if (i % 37 == 36) {
        expect(session.undo(), isTrue);
        continue;
      }
      SudokuMove move;
      do {
        move = cast(rng.nextInt(1 << 13));
      } while (!rules.isLegal(session.state, move));
      expect(session.play([move]), isNotNull);
    }
    final text = jsonEncode(codec.encode(session, elapsedMs: 1234));
    final loaded = codec.decode(jsonDecode(text))!;
    expect(rules.hash(loaded.session.state), rules.hash(session.state));
    expect(loaded.session.state.cells, session.state.cells);
    expect(loaded.session.state.notes, session.state.notes);
    expect(loaded.session.groups, session.groups);
    expect(loaded.elapsedMs, 1234);
  });

  test('a save whose deal has clashing givens is refused', () {
    final json = jsonDecode(
      File('test/golden/sudoku/mid_game_save.json').readAsStringSync(),
    ) as Map<String, Object?>;
    final deal = json['deal']! as String;
    // Cell 1 holds a 1; a 1 in cell 2 clashes with it.
    expect(deal.substring(0, 3), '010');
    final edited = {...json, 'deal': '011${deal.substring(3)}'};
    expect(codec.decode(edited), isNull);
  });
}
