import 'dart:io';
import 'dart:typed_data';

import 'package:plainsimplegames_core/games/mines/deal.dart';
import 'package:plainsimplegames_core/games/mines/generator.dart';
import 'package:plainsimplegames_core/games/mines/grid.dart';
import 'package:plainsimplegames_core/games/mines/move.dart';
import 'package:plainsimplegames_core/games/mines/options.dart';
import 'package:plainsimplegames_core/games/mines/solver.dart';
import 'package:test/test.dart';

import 'fixtures.dart';

MinesOptions _options(int w, int h, int mines, {bool noGuess = false}) =>
    MinesOptions(width: w, height: h, mines: mines, noGuess: noGuess);

/// The four corners and the middle of a [w] × [h] board.
List<int> _firsts(int w, int h) => [
  0,
  w - 1,
  w * (h - 1),
  w * h - 1,
  (h ~/ 2) * w + w ~/ 2,
];

/// Exactly [o]'s mines, strictly increasing, none in the 3 × 3 block around [first].
void _expectFits(List<int> mines, MinesOptions o, int first, String why) {
  expect(mines.length, o.mines, reason: why);
  for (var i = 0; i < mines.length; i++) {
    expect(mines[i], inInclusiveRange(0, o.width * o.height - 1), reason: why);
    if (i > 0) expect(mines[i], greaterThan(mines[i - 1]), reason: why);
    final dx = (mines[i] % o.width - first % o.width).abs();
    final dy = (mines[i] ~/ o.width - first ~/ o.width).abs();
    expect(dx > 1 || dy > 1, isTrue, reason: '$why: mine ${mines[i]}');
  }
}

bool _clears(MinesOptions o, List<int> mines, int first) {
  final layout = Uint8List(o.width * o.height);
  for (final c in mines) {
    layout[c] = mineBit;
  }
  return MinesSolver(
    o.width,
    o.height,
    o.mines,
  ).clearFrom(layout, first).cleared;
}

/// Sheet §2's presets and the 40 × 40 board at the cap.
final _presets = [
  for (final (key, w, h, mines) in presets) (key, _options(w, h, mines)),
  ('cap', _options(40, 40, maxMines(40, 40))),
];

void main() {
  group('plain placement (sheet §4.2)', () {
    // Frozen: (width, height, mines, seed, first cell) → mine cells. Never edit these.
    const vectors = [
      ((9, 9, 10, 1, 40), [1, 17, 33, 34, 36, 37, 43, 47, 54, 67]),
      ((5, 5, 6, 42, 0), [4, 8, 13, 14, 15, 16]),
      ((5, 5, 6, 7, 24), [4, 12, 14, 17, 21, 22]),
      (
        (30, 16, 20, 12345, 29),
        [
          31, 43, 86, 120, 160, 165, 166, 174, 241, 267, //
          286, 291, 303, 351, 354, 378, 384, 409, 453, 461,
        ],
      ),
      (
        (8, 12, 24, 0xFFFFFFFF, 88),
        [
          5, 11, 13, 16, 19, 27, 29, 31, 37, 45, 46, 49, //
          52, 53, 57, 59, 67, 68, 69, 75, 76, 83, 84, 85,
        ],
      ),
      (
        (40, 40, 12, 3, 820),
        [45, 243, 282, 480, 1005, 1013, 1023, 1073, 1172, 1238, 1345, 1435],
      ),
    ];
    for (final ((w, h, mines, seed, first), expected) in vectors) {
      test('$w × $h, $mines mines, seed $seed, first $first', () {
        expect(plainMines(_options(w, h, mines), seed, first), expected);
      });
    }

    test('exact count and a free 3 × 3 on every shape, corners included', () {
      for (final (w, h) in [
        (5, 5),
        (9, 9),
        (30, 16),
        (16, 30),
        (40, 5),
        (40, 40),
      ]) {
        final o = _options(w, h, maxMines(w, h));
        for (final first in _firsts(w, h)) {
          for (final seed in [0, 1, 0xFFFFFFFF]) {
            final why = '$w × $h, first $first, seed $seed';
            final mines = plainMines(o, seed, first);
            _expectFits(mines, o, first, why);
            expect(plainMines(o, seed, first), mines, reason: '$why repeats');
          }
        }
      }
    });
  });

  group('no-guess placement (sheet §4.3)', () {
    for (final (key, plain) in _presets) {
      final o = _options(plain.width, plain.height, plain.mines, noGuess: true);
      final seeds = key == 'cap' ? 2 : 10;
      test('$key: the solver clears it from the first cell', () {
        final firsts = _firsts(o.width, o.height);
        for (var seed = 0; seed < seeds; seed++) {
          final first = firsts[seed % firsts.length];
          final why = '$key, seed $seed, first $first';
          final mines = noGuessMines(o, seed, first);
          _expectFits(mines, o, first, why);
          expect(_clears(o, mines, first), isTrue, reason: why);
        }
      });
    }

    test('small and narrow boards at the cap, from every corner', () {
      for (final (w, h) in [(5, 5), (40, 5), (5, 40)]) {
        final o = _options(w, h, maxMines(w, h), noGuess: true);
        for (final first in _firsts(w, h)) {
          for (var seed = 0; seed < 5; seed++) {
            final why = '$w × $h, seed $seed, first $first';
            final mines = noGuessMines(o, seed, first);
            _expectFits(mines, o, first, why);
            expect(_clears(o, mines, first), isTrue, reason: why);
          }
        }
      }
    });

    test('deterministic: same options, seed and first cell, same board', () {
      final o = _options(30, 16, 99, noGuess: true);
      expect(noGuessMines(o, 5, 100), noGuessMines(o, 5, 100));
    });

    // The budgets of sheet §4.3, as medians on the dev machine. Slow, so off by default:
    // TIMING=1 dart test test/games/mines/generator_test.dart -n budget
    for (final (name, o, seeds, budgetMs) in [
      ('Expert', _options(30, 24, 150, noGuess: true), 21, 500),
      ('40 × 40 at the cap', _options(40, 40, 400, noGuess: true), 11, 3000),
    ]) {
      test(
        'budget: $name median under $budgetMs ms',
        () {
          final times = <int>[];
          for (var seed = 0; seed < seeds; seed++) {
            final watch = Stopwatch()..start();
            noGuessMines(o, seed, _firsts(o.width, o.height)[seed % 5]);
            times.add(watch.elapsedMilliseconds);
          }
          times.sort();
          final median = times[seeds ~/ 2];
          stdout.writeln(
            '$name: median $median ms, max ${times.last} ms, $times',
          );
          expect(median, lessThan(budgetMs));
        },
        skip: Platform.environment['TIMING'] == null
            ? 'timing run: TIMING=1 dart test test/games/mines/generator_test.dart -n budget'
            : false,
        timeout: const Timeout(Duration(minutes: 2)),
      );
    }
  });

  group('dealOnFirstMove (sheet §4.1)', () {
    const plain = MinesOptions(width: 9, height: 9, mines: 10, noGuess: false);
    const fair = MinesOptions(width: 9, height: 9, mines: 10, noGuess: true);

    test('a reveal gets the plain or the no-guess placement', () {
      const first = MinesMove.reveal(40);
      expect(
        rules.dealOnFirstMove(plain, 7, first).mines,
        plainMines(plain, 7, 40),
      );
      expect(
        rules.dealOnFirstMove(fair, 7, first).mines,
        noGuessMines(fair, 7, 40),
      );
      final s = rules.start(fair, rules.dealOnFirstMove(fair, 7, first));
      expect(rules.isLegal(s, first), isTrue);
    });

    test('anything else gets the empty deal', () {
      for (final move in [
        const MinesMove.flag(40, on: true),
        const MinesMove.chord(40),
        const MinesMove.reveal(81), // off the 9 × 9 board
        cast(3), // not a move
      ]) {
        expect(
          identical(rules.dealOnFirstMove(fair, 7, move), MinesDeal.empty),
          isTrue,
          reason: 'move ${move.code}',
        );
      }
    });
  });
}
