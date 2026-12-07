import 'dart:convert';

import 'package:plainsimplegames_core/engine/deals_on_first_move.dart';
import 'package:plainsimplegames_core/engine/fnv32.dart';
import 'package:plainsimplegames_core/engine/rng.dart';
import 'package:plainsimplegames_core/engine/rules.dart';
import 'package:plainsimplegames_core/engine/save_codec.dart';
import 'package:plainsimplegames_core/engine/session.dart';
import 'package:test/test.dart';

/// A row of cells with one mine; a move opens a safe cell. Options: the number of cells. Deal:
/// the mine's cell, or -1 for the empty deal.
typedef _State = ({int cells, int mine, int opened});

/// The smallest game that deals on its first move (docs/ARCHITECTURE.md §4).
final class _Pick
    implements Rules<int, int, _State, int>, DealsOnFirstMove<int, int, int> {
  const _Pick();

  @override
  String get id => 'pick';
  @override
  int get rulesVersion => 1;
  @override
  int get defaultOptions => 8;
  @override
  Object? encodeOptions(int o) => o;
  @override
  int decodeOptions(Object? json) => json is int && json >= 2 && json <= 32
      ? json
      : throw const FormatException('cells');
  @override
  String statsKey(int o) => 'pick';

  @override
  int deal(int o, int seed) => -1;
  @override
  int dealOnFirstMove(int o, int seed, int first) {
    if (first < 0 || first >= o) return -1;
    final r = Rng(seed).nextInt(o - 1);
    return r < first ? r : r + 1;
  }

  @override
  Object? encodeDeal(int d) => d;
  @override
  int decodeDeal(Object? json) =>
      json is int && json >= -1 ? json : throw const FormatException('deal');
  @override
  _State start(int o, int deal) => deal < o
      ? (cells: o, mine: deal, opened: 0)
      : throw const FormatException('mine off the row');

  @override
  int encodeMove(int m) => m;
  @override
  int? decodeMove(int code) => code < 32 ? code : null;
  @override
  bool isLegal(_State s, int m) =>
      s.mine >= 0 &&
      m >= 0 &&
      m < s.cells &&
      m != s.mine &&
      s.opened & (1 << m) == 0;
  @override
  _State apply(_State s, int m) =>
      (cells: s.cells, mine: s.mine, opened: s.opened | 1 << m);
  @override
  Outcome outcome(_State s) =>
      s.mine >= 0 && s.opened == ((1 << s.cells) - 1) & ~(1 << s.mine)
      ? Outcome.won
      : Outcome.playing;
  @override
  int hash(_State s) =>
      const Fnv32().uint32(s.cells).uint32(s.mine + 1).uint32(s.opened).value;
}

const _rules = _Pick();
const _codec = SaveCodec(_rules);

Session<int, int, _State, int> _session(int deal, {int cells = 8}) =>
    Session(rules: _rules, options: cells, seed: 77, deal: deal);

/// [session]'s save as `AppStorage` writes and reads it: encoded, then through JSON text.
Map<String, Object?> _save(Session<int, int, _State, int> session) =>
    jsonDecode(jsonEncode(_codec.encode(session, elapsedMs: 0)))
        as Map<String, Object?>;

void main() {
  test('the empty deal refuses every move, and saves and loads fresh', () {
    final empty = _session(_rules.deal(8, 77));
    for (var cell = 0; cell < 8; cell++) {
      expect(empty.play([cell]), isNull);
    }
    final file = _save(empty);
    expect(file['deal'], -1);
    final loaded = _codec.decode(file)!.session;
    expect(loaded.started, isFalse);
    expect(loaded.state, empty.state);
  });

  test(
    'a game dealt on its first move plays it first, and a save replays it',
    () {
      const first = 3;
      final deal = _rules.dealOnFirstMove(8, 77, first);
      expect(deal, isNot(first));
      expect(
        _rules.dealOnFirstMove(8, 77, first),
        deal,
        reason: 'deterministic',
      );

      final live = _session(deal);
      final second = [0, 1, 2].firstWhere((c) => c != first && c != deal);
      expect(live.play([first]), isNotNull);
      expect(live.play([second]), isNotNull);

      final loaded = _codec.decode(_save(live))!.session;
      expect(loaded.deal, deal);
      expect(loaded.groups, [
        [first],
        [second],
      ]);
      expect(loaded.state, live.state);
      expect(loaded.undo(), isTrue);
      expect(
        loaded.state,
        _rules.apply(_rules.start(8, deal), first),
        reason: 'deal → start → apply(first), as live play',
      );
    },
  );

  test('a save whose deal does not fit its options is refused', () {
    final file = _save(_session(6))..['options'] = 4;
    expect(_codec.decode(file), isNull);
  });
}
