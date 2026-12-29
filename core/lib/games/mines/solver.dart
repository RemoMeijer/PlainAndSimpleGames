import 'dart:typed_data';

import 'grid.dart';

/// The fair check of docs/games/mines.md §4.5: finds cells that are certainly safe or certainly
/// mines, seeing only what a player sees, and checks whether a board can be cleared from a cell
/// without a guess (§4.3).
///
/// Make one per board size and mine count and call it as often as needed: the neighbour table is
/// built once.
final class MinesSolver {
  MinesSolver(this.width, this.height, this.mines, {this.workLimit = 100000})
    : _cells = width * height {
    _neighbours = Int32List(_cells * 8);
    _neighbourCount = Uint8List(_cells);
    for (var i = 0; i < _cells; i++) {
      for (final n in neighbours(i, width, height)) {
        _neighbours[i * 8 + _neighbourCount[i]++] = n;
      }
    }
  }

  final int width;
  final int height;

  /// The total mine count, known to the player and used by rule 3.
  final int mines;

  /// The most search steps rule 3 may spend on one group of border cells; past it, that group
  /// yields no deduction (sound, only less complete).
  final int workLimit;

  final int _cells;
  late final Int32List _neighbours;
  late final Uint8List _neighbourCount;

  // Per-cell solver states.
  static const _unknown = 0, _mine = 1, _safe = 2, _open = 3;

  /// The cells that are certainly safe and certainly mines on [board] (§3 bytes), each list in
  /// increasing order. Reads only the open bit and the numbers of open cells; never mines or
  /// flags. Only the tests call it; the generator uses [clearFrom].
  ({List<int> safe, List<int> mines}) deduce(Uint8List board) {
    final state = Uint8List(_cells);
    for (var i = 0; i < _cells; i++) {
      if (board[i] & openBit != 0) state[i] = _open;
    }
    _deduce(board, state, stopAtSafe: false);
    final safe = <int>[], mines = <int>[];
    for (var i = 0; i < _cells; i++) {
      if (state[i] == _safe) safe.add(i);
      if (state[i] == _mine) mines.add(i);
    }
    return (safe: safe, mines: mines);
  }

  /// Whether the board with the mines of [layout] (bit 4 of each byte, §3; nothing else is
  /// read) is cleared from [start] without a guess: open [start] with flood fill, then open every
  /// certainly safe cell until every safe cell is open or nothing new is certain.
  ///
  /// When stuck, `unsolved` lists the closed cells not known to be mines (increasing; empty when
  /// cleared), and `board` is what the player would see then (open bit and numbers).
  ({bool cleared, List<int> unsolved, Uint8List board}) clearFrom(
    Uint8List layout,
    int start,
  ) {
    var mineCount = 0;
    final truth = Uint8List(_cells);
    for (var i = 0; i < _cells; i++) {
      if (layout[i] & mineBit == 0) continue;
      mineCount++;
      for (var k = 0; k < _neighbourCount[i]; k++) {
        truth[_neighbours[i * 8 + k]]++;
      }
    }
    if (mineCount != mines) {
      throw ArgumentError.value(
        mineCount,
        'layout',
        'needs exactly $mines mines',
      );
    }
    if (layout[start] & mineBit != 0) {
      throw ArgumentError.value(start, 'start', 'is a mine');
    }
    final board = Uint8List(_cells);
    final state = Uint8List(_cells);
    final queue = Int32List(_cells);
    var opened = 0;
    void open(int cell) {
      if (state[cell] == _open) return;
      if (layout[cell] & mineBit != 0) {
        throw StateError('solver called mine $cell safe');
      }
      var head = 0, tail = 0;
      queue[tail++] = cell;
      state[cell] = _open;
      while (head < tail) {
        final c = queue[head++];
        board[c] = openBit | truth[c];
        opened++;
        if (truth[c] != 0) continue;
        for (var k = 0; k < _neighbourCount[c]; k++) {
          final n = _neighbours[c * 8 + k];
          if (state[n] == _open) continue;
          state[n] = _open;
          queue[tail++] = n;
        }
      }
    }

    open(start);
    while (opened < _cells - mines) {
      _deduce(board, state, stopAtSafe: true);
      var any = false;
      for (var i = 0; i < _cells; i++) {
        if (state[i] != _safe) continue;
        open(i);
        any = true;
      }
      if (!any) break;
    }
    final cleared = opened == _cells - mines;
    return (
      cleared: cleared,
      unsolved: [
        for (var i = 0; i < _cells && !cleared; i++)
          if (state[i] == _unknown) i,
      ],
      board: board,
    );
  }

  /// Applies rules 1 and 2 until they find nothing, then rule 3, and repeats. With [stopAtSafe]
  /// it returns as soon as a safe cell is known, before the costly rule 3.
  void _deduce(Uint8List board, Uint8List state, {required bool stopAtSafe}) {
    while (true) {
      var changed = _simpleRules(board, state);
      if (!changed) {
        if (stopAtSafe && state.contains(_safe)) return;
        changed = _enumerate(board, state);
      }
      if (!changed) return;
    }
  }

  /// The closed neighbours of open [cell] whose state is still unknown, into [out]; returns the
  /// mines among them that the number still misses.
  int _load(Uint8List board, Uint8List state, int cell, List<int> out) {
    out.clear();
    var missing = board[cell] & 0x0F;
    for (var k = 0; k < _neighbourCount[cell]; k++) {
      final n = _neighbours[cell * 8 + k];
      if (state[n] == _unknown) out.add(n);
      if (state[n] == _mine) missing--;
    }
    return missing;
  }

  /// Marks every cell of [cells] as [to]; true when [cells] is not empty.
  bool _mark(Uint8List state, Iterable<int> cells, int to) {
    var any = false;
    for (final c in cells) {
      state[c] = to;
      any = true;
    }
    return any;
  }

  /// Rules 1 (one number) and 2 (one number's unknown cells inside another's), to a fixed point.
  /// Every count is read live from [state], so a mark made earlier in the pass is never stale.
  bool _simpleRules(Uint8List board, Uint8List state) {
    final a = <int>[], b = <int>[];
    var changedEver = false;
    var changed = true;
    while (changed) {
      changed = false;
      for (var i = 0; i < _cells; i++) {
        if (state[i] != _open) continue;
        final missA = _load(board, state, i, a);
        if (a.isEmpty) continue;
        if (missA == 0 || missA == a.length) {
          changed |= _mark(state, a, missA == 0 ? _safe : _mine);
          continue;
        }
        // Rule 2: every number sharing a cell with this one lies within two steps. [a] and its
        // count go stale only when a cell is marked, so they are reloaded only then: this is
        // most of the time a board takes to make.
        var missA2 = missA;
        var stale = false;
        for (var dy = -2; dy <= 2; dy++) {
          final y = i ~/ width + dy;
          if (y < 0 || y >= height) continue;
          for (var dx = -2; dx <= 2; dx++) {
            final x = i % width + dx;
            if (x < 0 || x >= width || (dx == 0 && dy == 0)) continue;
            final j = y * width + x;
            if (state[j] != _open) continue;
            if (stale) {
              missA2 = _load(board, state, i, a);
              stale = false;
            }
            if (a.isEmpty) continue;
            // All of [a] must touch j; none of it is j, which is open.
            var inside = true;
            for (final c in a) {
              final ex = c % width - x, ey = c ~/ width - y;
              if (ex > 1 || ex < -1 || ey > 1 || ey < -1) {
                inside = false;
                break;
              }
            }
            if (!inside) continue;
            final missB = _load(board, state, j, b);
            final rest = b.where((c) => !a.contains(c)).toList();
            final restMines = missB - missA2;
            if (rest.isEmpty) continue;
            if (restMines == 0 || restMines == rest.length) {
              _mark(state, rest, restMines == 0 ? _safe : _mine);
              changed = stale = true;
            }
          }
        }
      }
      changedEver |= changed;
    }
    return changedEver;
  }

  /// Rule 3: per connected group of border cells, every arrangement that fits its numbers,
  /// sorted by how many mines it uses; then the total mine count decides which of those counts
  /// can happen. A cell is certain when it is the same in every arrangement still possible.
  bool _enumerate(Uint8List board, Uint8List state) {
    var remaining = mines;
    for (var i = 0; i < _cells; i++) {
      if (state[i] == _mine) remaining--;
    }
    // Group the border cells: two are linked when one number sees both.
    final group = Int32List(_cells)..fillRange(0, _cells, -1);
    final groups = <List<int>>[];
    final scratch = <int>[];
    for (var i = 0; i < _cells; i++) {
      if (state[i] != _unknown || group[i] >= 0 || !_onBorder(state, i)) {
        continue;
      }
      final cells = <int>[i];
      group[i] = groups.length;
      for (var h = 0; h < cells.length; h++) {
        final c = cells[h];
        for (var k = 0; k < _neighbourCount[c]; k++) {
          final n = _neighbours[c * 8 + k];
          if (state[n] != _open) continue;
          _load(board, state, n, scratch);
          for (final u in scratch) {
            if (group[u] >= 0) continue;
            group[u] = groups.length;
            cells.add(u);
          }
        }
      }
      groups.add(cells);
    }
    var others = 0;
    for (var i = 0; i < _cells; i++) {
      if (state[i] == _unknown && group[i] < 0) others++;
    }
    if (remaining < 0) return false;

    final tables = [
      for (final cells in groups)
        _GroupSearch(this, board, state, cells, remaining)..run(),
    ];
    // sums[g]: which mine totals the groups other than g can reach together (capped at remaining).
    List<bool> combine(List<bool> a, List<bool> b) {
      final out = List.filled(remaining + 1, false);
      for (var x = 0; x <= remaining; x++) {
        if (!a[x]) continue;
        for (var y = 0; x + y <= remaining && y < b.length; y++) {
          if (b[y]) out[x + y] = true;
        }
      }
      return out;
    }

    final none = List.filled(remaining + 1, false)..[0] = true;
    final prefix = <List<bool>>[none];
    for (final t in tables) {
      prefix.add(combine(prefix.last, t.counts));
    }
    final suffix = List<List<bool>>.filled(tables.length + 1, none);
    for (var g = tables.length - 1; g >= 0; g--) {
      suffix[g] = combine(suffix[g + 1], tables[g].counts);
    }
    // A total over all groups is possible when the other closed cells can hold what is left.
    bool fits(int total) => total <= remaining && remaining - total <= others;

    var changed = false;
    for (var g = 0; g < tables.length; g++) {
      final t = tables[g];
      if (t.aborted) continue;
      final rest = combine(prefix[g], suffix[g + 1]);
      final possible = <int>[
        for (var k = 0; k <= remaining && k < t.counts.length; k++)
          if (t.counts[k] && _anyFits(rest, k, fits)) k,
      ];
      if (possible.isEmpty) return false; // the numbers contradict each other
      for (var c = 0; c < t.cells.length; c++) {
        var seen = 0;
        for (final k in possible) {
          seen |= t.seen[k]![c];
        }
        if (seen == _GroupSearch.wasMine || seen == _GroupSearch.wasSafe) {
          state[t.cells[c]] = seen == _GroupSearch.wasMine ? _mine : _safe;
          changed = true;
        }
      }
    }
    if (others > 0) {
      final all = prefix.last;
      final left = {
        for (var s = 0; s <= remaining; s++)
          if (all[s] && fits(s)) remaining - s,
      };
      if (left.length == 1) {
        final to = left.single == 0
            ? _safe
            : (left.single == others ? _mine : -1);
        if (to >= 0) {
          for (var i = 0; i < _cells; i++) {
            if (state[i] == _unknown && group[i] < 0) {
              state[i] = to;
              changed = true;
            }
          }
        }
      }
    }
    return changed;
  }

  static bool _anyFits(List<bool> rest, int k, bool Function(int) fits) {
    for (var s = 0; s < rest.length; s++) {
      if (rest[s] && fits(s + k)) return true;
    }
    return false;
  }

  bool _onBorder(Uint8List state, int cell) {
    for (var k = 0; k < _neighbourCount[cell]; k++) {
      if (state[_neighbours[cell * 8 + k]] == _open) return true;
    }
    return false;
  }
}

/// The exhaustive search of rule 3 for one group of border cells.
final class _GroupSearch {
  _GroupSearch(
    MinesSolver solver,
    Uint8List board,
    Uint8List state,
    this.cells,
    this._cap,
  ) : _limit = solver.workLimit,
      counts = List.filled(cells.length + 1, false),
      seen = List.filled(cells.length + 1, null),
      _value = Uint8List(cells.length) {
    final local = <int, int>{
      for (var i = 0; i < cells.length; i++) cells[i]: i,
    };
    final byCell = [for (final _ in cells) <int>[]];
    final unknown = <int>[];
    final numbers = <int>{};
    for (final c in cells) {
      for (var k = 0; k < solver._neighbourCount[c]; k++) {
        final n = solver._neighbours[c * 8 + k];
        if (state[n] == MinesSolver._open) numbers.add(n);
      }
    }
    for (final n in numbers) {
      final missing = solver._load(board, state, n, unknown);
      final id = _need.length;
      _need.add(missing);
      _placed.add(0);
      _left.add(unknown.length);
      for (final u in unknown) {
        byCell[local[u]!].add(id);
      }
    }
    _constraintsOf = byCell;
  }

  static const wasMine = 1, wasSafe = 2;

  final List<int> cells;

  /// counts[k]: some arrangement uses exactly k mines.
  final List<bool> counts;

  /// seen[k][c]: [wasMine] and/or [wasSafe], what cell c was over the arrangements with k mines.
  final List<Uint8List?> seen;

  bool aborted = false;

  final int _cap;
  final int _limit;
  int _work = 0;
  final Uint8List _value;
  final _need = <int>[], _placed = <int>[], _left = <int>[];
  late final List<List<int>> _constraintsOf;

  void run() {
    _search(0, 0);
    if (!aborted) return;
    // Unknown counts: any is possible, and no cell is certain.
    counts.fillRange(0, counts.length, true);
  }

  void _search(int pos, int mines) {
    if (aborted) return;
    if (++_work > _limit) {
      aborted = true;
      return;
    }
    if (pos == cells.length) {
      counts[mines] = true;
      final s = seen[mines] ??= Uint8List(cells.length);
      for (var c = 0; c < cells.length; c++) {
        s[c] |= _value[c] == 1 ? wasMine : wasSafe;
      }
      _work += cells.length;
      return;
    }
    for (var v = 0; v <= 1; v++) {
      if (mines + v > _cap) return;
      var ok = true;
      for (final id in _constraintsOf[pos]) {
        _placed[id] += v;
        _left[id]--;
        if (_placed[id] > _need[id] || _placed[id] + _left[id] < _need[id]) {
          ok = false;
        }
      }
      _value[pos] = v;
      if (ok) _search(pos + 1, mines + v);
      for (final id in _constraintsOf[pos]) {
        _placed[id] -= v;
        _left[id]++;
      }
    }
  }
}
