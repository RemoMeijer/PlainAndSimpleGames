// Finds the Klondike deals that can be won and writes them into the table in
// core/lib/games/klondike/winnable.dart (docs/games/klondike.md §4, C6):
//
//   dart run tool/winnable_deals.dart        (from the repo root; about 1.5 h on 12 cores)
//
// Seeds 0–32767 are checked for draw one, 32768–65535 for draw three, with every card known
// (a "thoughtful" solver, as other winnable-deal lists use). A seed is marked only when the
// search found a won game AND that game replays to won through KlondikeRules, so a bug in the
// search can only lose deals, never mark one that can't be won. A deal the search gives up on
// (more than [_budget] positions) counts as not winnable.
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';

import 'package:plainsimplegames_core/engine/rules.dart';
import 'package:plainsimplegames_core/games/klondike/auto.dart';
import 'package:plainsimplegames_core/games/klondike/move.dart';
import 'package:plainsimplegames_core/games/klondike/options.dart';
import 'package:plainsimplegames_core/games/klondike/rules.dart';
import 'package:plainsimplegames_core/games/klondike/winnable.dart';

const _rules = KlondikeRules();

/// Positions the search may visit per deal before it gives up.
const _budget = 400000;

const _table = 'core/lib/games/klondike/winnable.dart';
const _begin = '// The table starts here: tool/winnable_deals.dart writes it.';
const _end = '// The table ends here.';

Future<void> main(List<String> args) async {
  if (args.isNotEmpty && args.first == '--solve') {
    _printSolutions(args.skip(1).map(int.parse));
    return;
  }
  final workers = Platform.numberOfProcessors;
  const total = 2 * winnableRange;
  final chunk = (total / workers).ceil();
  final watch = Stopwatch()..start();
  final results = await Future.wait([
    for (var w = 0; w < workers; w++)
      Isolate.run(
        () => _solveRange(w * chunk, ((w + 1) * chunk).clamp(0, total)),
      ),
  ]);
  final bits = List.filled(total ~/ 8, 0);
  var won = 0;
  var gaveUp = 0;
  var oneWon = 0;
  for (final (seeds, unknown) in results) {
    gaveUp += unknown;
    for (final seed in seeds) {
      bits[seed >> 3] |= 1 << (seed & 7);
      won++;
      if (seed < winnableRange) oneWon++;
    }
  }
  stdout
    ..writeln('draw one:   $oneWon of $winnableRange winnable')
    ..writeln('draw three: ${won - oneWon} of $winnableRange winnable')
    ..writeln('gave up on $gaveUp deals; ${watch.elapsed.inSeconds} s');
  _write(base64.encode(bits));
}

/// Prints each seed's solving moves as JSON (`{seed, draw, moves}` with move codes), for
/// core/test/golden/klondike/winnable_solutions.json:  dart run tool/winnable_deals.dart --solve 3 7
void _printSolutions(Iterable<int> seeds) {
  final entries = <Map<String, Object>>[];
  for (final seed in seeds) {
    final draw = seed < winnableRange ? DrawCount.one : DrawCount.three;
    final moves = _Solver(draw.cards)
        .solve(_Position.dealt(KlondikeOptions(draw: draw), seed));
    if (moves == null) throw StateError('seed $seed: no solution');
    entries.add({
      'seed': seed,
      'draw': draw.cards,
      'moves': [for (final m in moves) m.code],
    });
  }
  stdout.writeln(const JsonEncoder.withIndent('  ').convert(entries));
}

/// The winnable seeds in [from, to), and how many deals the search gave up on.
(List<int>, int) _solveRange(int from, int to) {
  final won = <int>[];
  var gaveUp = 0;
  for (var seed = from; seed < to; seed++) {
    final options = KlondikeOptions(
      draw: seed < winnableRange ? DrawCount.one : DrawCount.three,
    );
    final solver = _Solver(options.draw.cards);
    final List<KlondikeMove>? moves;
    try {
      moves = solver.solve(_Position.dealt(options, seed));
    } on _GaveUp {
      gaveUp++;
      continue;
    }
    if (moves != null && _replaysToWon(options, seed, moves)) won.add(seed);
    if ((seed - from + 1) % 500 == 0) {
      stdout.writeln('seeds $from–${to - 1}: ${seed - from + 1} done');
    }
  }
  return (won, gaveUp);
}

/// Whether [moves], then the automatic finish, win the deal of [seed] under the game's own rules.
bool _replaysToWon(
  KlondikeOptions options,
  int seed,
  List<KlondikeMove> moves,
) {
  var state = _rules.start(options, _rules.deal(options, seed));
  for (final move in [...moves, null]) {
    if (move == null) {
      for (final finish in autoComplete(state)) {
        state = _rules.apply(state, finish);
      }
      break;
    }
    if (!_rules.isLegal(state, move)) return false;
    state = _rules.apply(state, move);
  }
  return _rules.outcome(state) == Outcome.won;
}

void _write(String table) {
  final file = File(_table);
  final source = file.readAsStringSync();
  final start = source.indexOf(_begin);
  final end = source.indexOf(_end);
  if (start < 0 || end < start) {
    throw StateError('$_table has no table markers');
  }
  final lines = StringBuffer('$_begin\nconst _table =\n');
  for (var i = 0; i < table.length; i += 88) {
    final part = table.substring(i, (i + 88).clamp(0, table.length));
    lines.write("    '$part'${i + 88 >= table.length ? ';' : ''}\n");
  }
  file.writeAsStringSync(source.replaceRange(start, end, lines.toString()));
  stdout.writeln('wrote $_table');
}

final class _GaveUp implements Exception {}

int _suit(int card) => card ~/ 13;
int _rank(int card) => card % 13;
bool _red(int card) => _suit(card) == 1 || _suit(card) == 2;

/// The game's piles as the core numbers them (state.dart).
const _wastePile = 1;
const _foundationPile = 2;
const _columnPile = 6;

/// A mutable copy of a board, for the search only. Columns, stock and waste keep the core's
/// order (bottom → top), foundations only their length.
final class _Position {
  _Position(this.columns, this.down, this.foundations, this.stock, this.waste);

  factory _Position.dealt(KlondikeOptions options, int seed) {
    final s = _rules.start(options, _rules.deal(options, seed));
    return _Position(
      [for (var c = 0; c < 7; c++) List.of(s.piles[_columnPile + c])],
      List.of(s.down),
      List.filled(4, 0),
      List.of(s.piles[0]),
      List.of(s.piles[_wastePile]),
    );
  }

  final List<List<int>> columns;
  final List<int> down;
  final List<int> foundations;
  List<int> stock;
  List<int> waste;

  _Position copy() => _Position(
    [for (final c in columns) List.of(c)],
    List.of(down),
    List.of(foundations),
    List.of(stock),
    List.of(waste),
  );

  bool fitsFoundation(int card) => foundations[_suit(card)] == _rank(card);

  /// Whether nothing could ever need [card] in a column: both cards of the other colour one
  /// rank lower are on the foundations already. Aces and twos always.
  bool isSafe(int card) {
    final r = _rank(card);
    if (r <= 1) return true;
    final others = _red(card) ? const [0, 3] : const [1, 2];
    return foundations[others[0]] >= r && foundations[others[1]] >= r;
  }

  bool fitsOn(int card, List<int> column) => column.isEmpty
      ? _rank(card) == 12
      : _rank(column.last) == _rank(card) + 1 &&
            _red(column.last) != _red(card);

  /// One step through the stock, as the core's draw and recycle do it.
  KlondikeMove step(int draw) {
    if (stock.isEmpty) {
      stock = waste.reversed.toList();
      waste = [];
      return const KlondikeMove.recycle();
    }
    final kept = stock.length - draw.clamp(0, stock.length);
    waste.addAll(stock.sublist(kept).reversed);
    stock.removeRange(kept, stock.length);
    return const KlondikeMove.draw();
  }

  int key() {
    var h = _fnv(-3750763034362895579, foundations);
    h = _fnv(_fnv(h, stock), const [99]);
    h = _fnv(_fnv(h, waste), const [98]);
    // Columns are interchangeable for winning, so their order doesn't count.
    final columnKeys = [
      for (var c = 0; c < 7; c++)
        _fnv(_fnv(-3750763034362895579, [down[c]]), columns[c]),
    ]..sort();
    return _fnv(h, columnKeys);
  }

  static int _fnv(int h, List<int> values) {
    for (final v in values) {
      h = (h ^ v) * 0x100000001b3;
    }
    return h;
  }
}

/// A move of the search: [steps] draws or recycles, then [count] cards from pile [from] to
/// pile [to] (core numbering).
typedef _Move = ({int steps, int from, int to, int count});

final class _Solver {
  _Solver(this.draw);

  final int draw;
  final _seen = <int>{};
  final _path = <KlondikeMove>[];
  var _nodes = 0;

  List<KlondikeMove>? solve(_Position start) =>
      _search(start) ? List.of(_path) : null;

  bool _search(_Position p) {
    if (++_nodes > _budget) throw _GaveUp();
    final mark = _path.length;
    _playSafe(p);
    if (p.stock.isEmpty && p.waste.isEmpty && p.down.every((d) => d == 0)) {
      return true; // The automatic finish wins from here.
    }
    if (_seen.add(p.key())) {
      for (final move in _moves(p)) {
        final next = p.copy();
        final before = _path.length;
        _apply(next, move);
        if (_search(next)) return true;
        _path.removeRange(before, _path.length);
      }
    }
    _path.removeRange(mark, _path.length);
    return false;
  }

  /// Plays every top card that can go up and that nothing could ever need.
  void _playSafe(_Position p) {
    for (var played = true; played;) {
      played = false;
      if (p.waste.isNotEmpty &&
          p.fitsFoundation(p.waste.last) &&
          p.isSafe(p.waste.last)) {
        _apply(p, (
          steps: 0,
          from: _wastePile,
          to: _foundationPile + _suit(p.waste.last),
          count: 1,
        ));
        played = true;
      }
      for (var c = 0; c < 7; c++) {
        final column = p.columns[c];
        if (column.isNotEmpty &&
            p.fitsFoundation(column.last) &&
            p.isSafe(column.last)) {
          _apply(p, (
            steps: 0,
            from: _columnPile + c,
            to: _foundationPile + _suit(column.last),
            count: 1,
          ));
          played = true;
        }
      }
    }
  }

  void _apply(_Position p, _Move m) {
    for (var i = 0; i < m.steps; i++) {
      _path.add(p.step(draw));
    }
    final List<int> source;
    if (m.from == _wastePile) {
      source = p.waste;
    } else if (m.from < _columnPile) {
      source = const [];
      p.foundations[m.from - _foundationPile]--;
    } else {
      source = p.columns[m.from - _columnPile];
    }
    final List<int> cards;
    if (m.from >= _foundationPile && m.from < _columnPile) {
      final suit = m.from - _foundationPile;
      cards = [suit * 13 + p.foundations[suit]];
    } else {
      cards = source.sublist(source.length - m.count);
      source.removeRange(source.length - m.count, source.length);
    }
    if (m.to < _columnPile) {
      p.foundations[m.to - _foundationPile]++;
    } else {
      p.columns[m.to - _columnPile].addAll(cards);
    }
    if (m.from >= _columnPile) {
      final c = m.from - _columnPile;
      if (p.down[c] > 0 && p.down[c] == source.length) p.down[c]--;
    }
    _path.add(KlondikeMove.move(from: m.from, to: m.to, count: m.count));
  }

  /// The moves worth trying from [p], the most promising first.
  List<_Move> _moves(_Position p) {
    final up = <_Move>[];
    final reveal = <_Move>[];
    final other = <_Move>[];
    final back = <_Move>[];

    // Cards that can go on a column: the first empty column only, the others are the same.
    final firstEmpty = p.columns.indexWhere((c) => c.isEmpty);
    void toColumns(int card, int steps, int from, int count, List<_Move> into) {
      for (var t = 0; t < 7; t++) {
        if (_columnPile + t == from) continue;
        final target = p.columns[t];
        if (target.isEmpty && t != firstEmpty) continue;
        if (!p.fitsOn(card, target)) continue;
        into.add((steps: steps, from: from, to: _columnPile + t, count: count));
      }
    }

    for (var c = 0; c < 7; c++) {
      final column = p.columns[c];
      if (column.isEmpty) continue;
      final from = _columnPile + c;
      if (p.fitsFoundation(column.last)) {
        up.add((
          steps: 0,
          from: from,
          to: _foundationPile + _suit(column.last),
          count: 1,
        ));
      }
      for (var i = p.down[c]; i < column.length; i++) {
        final card = column[i];
        final whole = i == p.down[c];
        // A king that already heads its column gains nothing from another empty one.
        if (whole && i == 0 && _rank(card) == 12) continue;
        // Splitting a run helps only when the card it uncovers can then go up.
        if (!whole && !p.fitsFoundation(column[i - 1])) continue;
        toColumns(
          card,
          0,
          from,
          column.length - i,
          whole && p.down[c] > 0 ? reveal : other,
        );
      }
    }
    if (p.waste.isNotEmpty) {
      final card = p.waste.last;
      if (p.fitsFoundation(card)) {
        up.add((
          steps: 0,
          from: _wastePile,
          to: _foundationPile + _suit(card),
          count: 1,
        ));
      }
      toColumns(card, 0, _wastePile, 1, other);
    }
    // Every other card the stock can bring to the top of the waste, by its fewest steps.
    for (final (card, steps) in _talonTops(p)) {
      if (p.fitsFoundation(card)) {
        up.add((
          steps: steps,
          from: _wastePile,
          to: _foundationPile + _suit(card),
          count: 1,
        ));
      }
      toColumns(card, steps, _wastePile, 1, other);
    }
    for (var suit = 0; suit < 4; suit++) {
      final height = p.foundations[suit];
      if (height < 2) continue;
      final card = suit * 13 + height - 1;
      if (p.isSafe(card)) continue;
      toColumns(card, 0, _foundationPile + suit, 1, back);
    }
    reveal.sort((a, b) {
      final da = p.down[a.from - _columnPile];
      final db = p.down[b.from - _columnPile];
      return db.compareTo(da);
    });
    return [...up, ...reveal, ...other, ...back];
  }

  /// Each card that one or more draws (and recycles) bring to the top of the waste, with the
  /// fewest steps that do it. The rest of this pass, a recycle and one whole pass see them all.
  List<(int, int)> _talonTops(_Position p) {
    final talon = p.stock.length + p.waste.length;
    if (talon == 0) return const [];
    final sim = _Position(
      const [],
      const [],
      const [],
      List.of(p.stock),
      List.of(p.waste),
    );
    final limit =
        (p.stock.length / draw).ceil() + 1 + (talon / draw).ceil() + 1;
    final first = <int, int>{};
    final current = p.waste.isEmpty ? -1 : p.waste.last;
    for (var steps = 1; steps <= limit; steps++) {
      sim.step(draw);
      if (sim.waste.isEmpty) continue;
      final top = sim.waste.last;
      if (top != current) first.putIfAbsent(top, () => steps);
    }
    return [for (final e in first.entries) (e.key, e.value)];
  }
}
