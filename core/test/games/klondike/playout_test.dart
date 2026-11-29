import 'package:plainsimplegames_core/engine/fnv32.dart';
import 'package:plainsimplegames_core/engine/rng.dart';
import 'package:plainsimplegames_core/engine/rules.dart';
import 'package:plainsimplegames_core/games/klondike/cards.dart';
import 'package:plainsimplegames_core/games/klondike/move.dart';
import 'package:plainsimplegames_core/games/klondike/options.dart';
import 'package:plainsimplegames_core/games/klondike/state.dart';
import 'package:test/test.dart';

import 'fixtures.dart';

const _steps = 300;

/// The end of each playout: (final hash, recycles, FNV-1a of the codes played, two bytes each).
/// Each playout starts at `start(options, deal(seed))` and plays `_steps` moves, each picked by
/// `Rng(seed).nextInt` among the legal codes in ascending order. The values were computed from
/// the sheet, not from this code (§3–§5: PCG32, layout, legality, apply, FNV-1a), so they pin
/// the rules as well as the hash.
const _expected = {
  (0, DrawCount.one): (1127892103, 4, 994919856),
  (0, DrawCount.three): (977353051, 11, 2495169865),
  (42, DrawCount.one): (3142105185, 6, 1606152247),
  (42, DrawCount.three): (101538176, 13, 157441753),
  (4711, DrawCount.one): (1558337820, 2, 1253568250),
  (4711, DrawCount.three): (2261085371, 10, 2801506814),
  (7, DrawCount.one): (4219450397, 2, 906277516),
  (7, DrawCount.three): (3164174497, 8, 757872382),
};

/// Codes outside [0, 2^14) that isLegal must also answer without throwing.
final _outsideCodes = [-1, -1540, 1 << 14, (1 << 14) | 1, (1 << 14) | 1540];

/// Every invariant a reachable state has (sheet §3, §5).
void _checkState(KlondikeState s) {
  final all = [for (final pile in s.piles) ...pile]..sort();
  expect(all, [for (var c = 0; c < 52; c++) c], reason: 'each card once');
  for (var c = 0; c < columnCount; c++) {
    final column = s.piles[firstColumnPile + c];
    final hidden = s.down[c];
    expect(hidden, inInclusiveRange(0, column.length), reason: 'down $c');
    // A column never shows only face-down cards: the top one turns over (C4).
    if (hidden > 0) expect(column.length, greaterThan(hidden));
    for (var i = hidden + 1; i < column.length; i++) {
      final (under, over) = (column[i - 1], column[i]);
      expect(rankOf(over), rankOf(under) - 1, reason: 'run in column $c');
      expect(isRed(over), isNot(isRed(under)), reason: 'run in column $c');
    }
  }
  for (var suit = 0; suit < 4; suit++) {
    final foundation = s.piles[firstFoundationPile + suit];
    expect(foundation, [
      for (var r = 0; r < foundation.length; r++) suit * 13 + r,
    ]);
  }
  expect(s.fan, inInclusiveRange(0, s.draw.cards));
  expect(s.fan, lessThanOrEqualTo(s.piles[wastePile].length));
  final copy = KlondikeState(
    piles: [for (final pile in s.piles) List.unmodifiable(pile)],
    down: List.of(s.down),
    draw: s.draw,
    recycles: s.recycles,
    fan: s.fan,
    moves: s.moves,
  );
  expect(rules.hash(s), rules.hash(s));
  expect(rules.hash(copy), rules.hash(s), reason: 'hash depends on values');
  expect(
    rules.outcome(s),
    s.piles.sublist(2, 6).every((f) => f.length == 13)
        ? Outcome.won
        : Outcome.playing,
  );
}

/// The legal codes in [s], asking isLegal about every code below 2^14 cast to a move; it must
/// never throw, and it must agree with the moves decodeMove gives.
List<KlondikeMove> _legal(KlondikeState s) {
  final legal = [
    for (var code = 0; code < 1 << 14; code++)
      if (rules.isLegal(s, cast(code))) cast(code),
  ];
  for (final code in _outsideCodes) {
    expect(rules.isLegal(s, cast(code)), isFalse, reason: '$code');
  }
  expect(legal, legalMoves(s));
  return legal;
}

/// What a playout did, so a test can tell it exercised every rule.
enum _Seen {
  draw,
  recycle,
  turnOver,
  toFoundation,
  fromFoundation,
  run,
  kingToEmpty,
  fromWaste,
}

/// Checks one step: the input is left alone, the counters move as sheet §5 says, and only the
/// piles of the move are new lists.
Set<_Seen> _checkStep(
  KlondikeState before,
  KlondikeMove m,
  KlondikeState after,
) {
  final seen = <_Seen>{};
  expect(after.moves, before.moves + 1);
  expect(after.draw, before.draw);
  final touched = <int>{};
  switch (m.kind) {
    case KlondikeMoveKind.draw:
      seen.add(_Seen.draw);
      touched.addAll([stockPile, wastePile]);
      expect(after.recycles, before.recycles);
    case KlondikeMoveKind.recycle:
      seen.add(_Seen.recycle);
      touched.addAll([stockPile, wastePile]);
      expect(after.recycles, before.recycles + 1);
      expect(after.fan, 0);
    case KlondikeMoveKind.move:
      touched.addAll([m.from, m.to]);
      expect(after.recycles, before.recycles);
      expect(after.piles[m.to].length, before.piles[m.to].length + m.count);
      if (isFoundation(m.to)) seen.add(_Seen.toFoundation);
      if (isFoundation(m.from)) seen.add(_Seen.fromFoundation);
      if (m.count > 1) seen.add(_Seen.run);
      if (m.from == wastePile) seen.add(_Seen.fromWaste);
      if (isColumn(m.to) && before.piles[m.to].isEmpty) {
        seen.add(_Seen.kingToEmpty);
      }
      if (isColumn(m.from)) {
        final c = m.from - firstColumnPile;
        if (after.down[c] != before.down[c]) seen.add(_Seen.turnOver);
      }
  }
  for (var p = 0; p < pileCount; p++) {
    final same = identical(after.piles[p], before.piles[p]);
    expect(same, !touched.contains(p), reason: 'pile $p reused');
    if (!same) expect(() => after.piles[p].add(0), throwsUnsupportedError);
  }
  return seen;
}

void main() {
  for (final MapEntry(key: (seed, draw), value: (hash, recycles, codesHash))
      in _expected.entries) {
    test('seed $seed, draw ${draw.cards}: $_steps random legal moves', () {
      final options = KlondikeOptions(draw: draw);
      var s = rules.start(options, rules.deal(options, seed));
      final rng = Rng(seed);
      var codes = const Fnv32();
      final seen = <_Seen>{};
      _checkState(s);
      for (var step = 0; step < _steps; step++) {
        final legal = _legal(s);
        final m = legal[rng.nextInt(legal.length)];
        final before = snapshot(s);
        final after = rules.apply(s, m);
        expect(snapshot(s), before, reason: 'apply mutated its input');
        seen.addAll(_checkStep(s, m, after));
        _checkState(after);
        codes = codes.byte(m.code).byte(m.code >> 8);
        s = after;
      }
      expect(s.moves, _steps);
      expect(
        seen,
        _Seen.values.toSet(),
        reason: 'the playout tried every rule',
      );
      expect(
        (rules.hash(s), s.recycles, codes.value),
        (hash, recycles, codesHash),
      );
    });
  }
}
