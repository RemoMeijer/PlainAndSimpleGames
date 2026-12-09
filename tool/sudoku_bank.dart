// Makes the Sudoku bank and writes it into core/lib/games/sudoku/bank.dart
// (docs/games/sudoku.md §4.2):
//
//   dart run tool/sudoku_bank.dart        (from the repo root)
//
// Round r seeds the engine's Rng with r, so the same rounds give the same puzzles on every run.
// Rounds are worked in batches over all cores and read back in round order, so the bank does not
// depend on the number of cores either. Each round makes one full grid, then digs it twice: to
// an Easy puzzle of exactly 36 givens, and to a minimal puzzle that is kept if it grades Medium
// or Hard. A level takes the first puzzles that come, in round order, until it has [bankSize].
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:plainsimplegames_core/engine/rng.dart';
import 'package:plainsimplegames_core/games/sudoku/bank.dart';
import 'package:plainsimplegames_core/games/sudoku/exact_solver.dart';
import 'package:plainsimplegames_core/games/sudoku/grader.dart';

const _file = 'core/lib/games/sudoku/bank.dart';
const _begin = '// The bank starts here: tool/sudoku_bank.dart writes it.';
const _end = '// The bank ends here.';

const _easyGivens = 36;

/// Rounds per core in one batch: small enough to stop soon after the bank is full.
const _batchPerCore = 8;

typedef _Found = ({BankLevel level, Uint8List puzzle});

Future<void> main() async {
  final watch = Stopwatch()..start();
  final cores = Platform.numberOfProcessors;
  final lists = {for (final level in BankLevel.values) level: <Uint8List>[]};
  var round = 0;
  while (lists.values.any((list) => list.length < bankSize)) {
    final from = round;
    final batch = await Future.wait([
      for (var i = 0; i < cores * _batchPerCore; i++)
        Isolate.run(() => _round(from + i)),
    ]);
    round += batch.length;
    for (final found in batch.expand((found) => found)) {
      final list = lists[found.level]!;
      if (list.length < bankSize) list.add(found.puzzle);
    }
    stdout.writeln(
      '$round rounds, ${watch.elapsed.inSeconds} s: '
      '${[for (final l in BankLevel.values) '${l.name} ${lists[l]!.length}'].join(', ')}',
    );
  }
  _write({for (final level in BankLevel.values) level: _encode(lists[level]!)});
  stdout.writeln('$round rounds; ${watch.elapsed.inSeconds} s');
}

/// The puzzles round [seed] gives: at most one Easy and one Medium or Hard.
List<_Found> _round(int seed) {
  final rng = Rng(seed);
  final solution = _randomSolution(rng);
  final found = <_Found>[];
  final easy = _dig(solution, rng, stopAt: _easyGivens, tier: Tier.easy);
  if (easy != null) found.add((level: BankLevel.easy, puzzle: easy));
  final minimal = _dig(solution, rng, stopAt: 0, tier: null);
  if (minimal != null) {
    final level = switch (grade(minimal).tier) {
      Tier.medium => BankLevel.medium,
      Tier.hard => BankLevel.hard,
      _ => null,
    };
    if (level != null) found.add((level: level, puzzle: minimal));
  }
  return found;
}

/// A full valid grid by backtracking, trying each cell's numbers in a random order.
Uint8List _randomSolution(Rng rng) {
  final grid = Uint8List(81);
  final orders = [for (var i = 0; i < 81; i++) _shuffled(rng)];
  bool fits(int cell, int number) {
    final row = cell ~/ 9, column = cell % 9;
    for (var i = 0; i < 9; i++) {
      if (grid[row * 9 + i] == number || grid[i * 9 + column] == number) {
        return false;
      }
    }
    final top = row ~/ 3 * 3, left = column ~/ 3 * 3;
    for (var r = top; r < top + 3; r++) {
      for (var c = left; c < left + 3; c++) {
        if (grid[r * 9 + c] == number) return false;
      }
    }
    return true;
  }

  final next = List.filled(81, 0);
  var cell = 0;
  while (cell < 81) {
    var placed = false;
    while (next[cell] < 9 && !placed) {
      final number = orders[cell][next[cell]++];
      if (fits(cell, number)) {
        grid[cell] = number;
        placed = true;
      }
    }
    if (placed) {
      cell++;
    } else {
      next[cell] = 0;
      grid[cell] = 0;
      cell--;
      grid[cell] = 0;
    }
  }
  return grid;
}

List<int> _shuffled(Rng rng) {
  final numbers = [1, 2, 3, 4, 5, 6, 7, 8, 9];
  rng.shuffle(numbers);
  return numbers;
}

/// Removes givens one by one in a random order, keeping a removal only when the solution stays
/// unique (and, with [tier], the grader limited to it still solves the puzzle). Stops at
/// [stopAt] givens; null when it can't get that low.
Uint8List? _dig(
  Uint8List solution,
  Rng rng, {
  required int stopAt,
  Tier? tier,
}) {
  final puzzle = Uint8List.fromList(solution);
  final order = [for (var i = 0; i < 81; i++) i];
  rng.shuffle(order);
  var givens = 81;
  for (final cell in order) {
    if (givens == stopAt) break;
    final number = puzzle[cell];
    puzzle[cell] = 0;
    final ok =
        solveExact(puzzle).count == SolutionCount.one &&
        (tier == null || grade(puzzle, limit: tier).tier != null);
    if (ok) {
      givens--;
    } else {
      puzzle[cell] = number;
    }
  }
  return givens == stopAt || stopAt == 0 ? puzzle : null;
}

/// One level's puzzles in the encoding of bank.dart.
String _encode(List<Uint8List> puzzles) {
  final bytes = BytesBuilder();
  for (final puzzle in puzzles) {
    final mask = Uint8List(11);
    final numbers = <int>[];
    for (var cell = 0; cell < 81; cell++) {
      if (puzzle[cell] == 0) continue;
      mask[cell ~/ 8] |= 1 << (cell % 8);
      numbers.add(puzzle[cell]);
    }
    if (numbers.length.isOdd) numbers.add(0);
    bytes.add(mask);
    for (var i = 0; i < numbers.length; i += 2) {
      bytes.addByte(numbers[i] << 4 | numbers[i + 1]);
    }
  }
  return base64.encode(bytes.toBytes());
}

void _write(Map<BankLevel, String> strings) {
  final file = File(_file);
  final source = file.readAsStringSync();
  final start = source.indexOf(_begin);
  final end = source.indexOf(_end);
  if (start < 0 || end < start) throw StateError('$_file has no bank markers');
  final out = StringBuffer('$_begin\n');
  for (final MapEntry(:key, :value) in strings.entries) {
    out.write('const _${key.name} =\n');
    for (var i = 0; i < value.length; i += 100) {
      final part = value.substring(i, (i + 100).clamp(0, value.length));
      out.write("    '$part'${i + 100 >= value.length ? ';' : ''}\n");
    }
  }
  file.writeAsStringSync(source.replaceRange(start, end, out.toString()));
  stdout.writeln('wrote $_file');
}
