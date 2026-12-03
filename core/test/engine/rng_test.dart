import 'package:plainsimplegames_core/engine/rng.dart';
import 'package:test/test.dart';

// Every value below is frozen forever (docs/ARCHITECTURE.md §9, "Stable forever"): each "Deal #N"
// is a seed, so these outputs decide which deal every deal number gives. A failing vector means
// the change gives every deal number a different deal. Fix the code, never the vector. Each
// vector was cross-checked against an independent Python implementation of the PCG reference.

/// The first outputs of PCG's `pcg32-demo` (seed 42, stream 54): the external anchor.
const _seed42 = [
  0xa15c02b7,
  0x7b47f409,
  0xba1d3330,
  0x83d2f293,
  0xbfa4784b,
  0xcbed606e,
];

List<int> _raw(Rng rng, int count) => [
  for (var k = 0; k < count; k++) rng.nextUint32(),
];

List<int> _ints(Rng rng, int n, int count) => [
  for (var k = 0; k < count; k++) rng.nextInt(n),
];

/// `[0, 1, …, 51]` shuffled by `Rng(seed)`.
List<int> _shuffled(int seed) {
  final items = List.generate(52, (i) => i);
  Rng(seed).shuffle(items);
  return items;
}

void main() {
  // The external anchor for nextInt and shuffle: after its six raw outputs, PCG's pcg32-demo
  // flips 65 coins, rolls 33 dice and shuffles a deck on the same generator, with the same
  // rejection sampling and Fisher–Yates loop. These are its published lines.
  test('continues pcg32-demo round 1', () {
    final rng = Rng(42);
    expect(_raw(rng, 6), _seed42);
    final coins = [for (var k = 0; k < 65; k++) rng.nextInt(2) == 1 ? 'H' : 'T']
        .join();
    final rolls = [for (var k = 0; k < 33; k++) rng.nextInt(6) + 1].join(' ');
    final deck = List.generate(52, (i) => i);
    rng.shuffle(deck);
    final cards = [
      for (final k in deck) 'A23456789TJQK'[k ~/ 4] + 'hcds'[k % 4],
    ].join(' ');
    expect(
      coins,
      'HHTTTHTHHHTHTTTHHHHHTTTHHHTHTHTHTTHTTTHHHHHHTTTTHHTTTTTHTTTTTTTHT',
    );
    expect(
      rolls,
      '3 4 1 1 2 2 3 2 4 3 2 4 3 3 5 2 3 1 3 1 5 1 4 1 5 6 4 6 6 2 6 3 3',
    );
    expect(
      cards,
      'Qd Ks 6d 3s 3d 4c 3h Td Kc 5c Jh Kd Jd As 4s 4h Ad Th Ac Jc 7s Qs 2s 7h Kh 2d '
      '6c Ah 4d Qh 9h 6s 5s 2c 9c Ts 8d 9s 3c 8c Js 5d 2h 6h 7d 8s 9d 5h 8h Qc 7c Tc',
    );
  });

  group('nextUint32', () {
    test('seed 42 reproduces the pcg32-demo output', () {
      expect(_raw(Rng(42), 6), _seed42);
    });

    test('seed 0', () {
      expect(_raw(Rng(0), 5), [
        0x47c28b93,
        0xb98f6a27,
        0x7d3dcb1e,
        0xf0761116,
        0x9cc33f5b,
      ]);
    });

    test('seed 0xFFFFFFFF', () {
      expect(_raw(Rng(0xFFFFFFFF), 5), [
        0x1836f28a,
        0x41720992,
        0x67039735,
        0xe39c0b28,
        0xdd934c44,
      ]);
    });

    test('a seed of 2^32 or more counts only its low 32 bits', () {
      expect(_raw(Rng(0x100000000 + 42), 6), _seed42);
    });
  });

  group('nextInt', () {
    test('n = 1 is always 0 and still takes one draw', () {
      final rng = Rng(42);
      expect(_ints(rng, 1, 5), [0, 0, 0, 0, 0]);
      expect(rng.nextUint32(), _seed42[5]);
    });

    test('n = 2', () {
      expect(_ints(Rng(42), 2, 10), [1, 1, 0, 1, 1, 0, 1, 1, 0, 0]);
    });

    test('n = 52', () {
      expect(_ints(Rng(42), 52, 10), [27, 45, 0, 31, 31, 42, 33, 9, 26, 40]);
    });

    test('n = 2^31 + 1 rejects draws below the threshold', () {
      const n = 0x80000001;
      expect(_ints(Rng(42), n, 6), [
        559678134,
        974992175,
        64156306,
        1067743306,
        1273847917,
        1069982636,
      ]);

      // The threshold is 2^31 - 1, so the second draw of seed 42 (0x7b47f409) is thrown away:
      // the second result comes from the third draw, and two results use up three draws.
      final rng = Rng(42);
      expect(rng.nextInt(n), _seed42[0] % n);
      final second = rng.nextInt(n);
      expect(second, isNot(_seed42[1] % n));
      expect(second, _seed42[2] % n);
      expect(rng.nextUint32(), _seed42[3]);
    });

    test('a draw equal to the threshold is kept', () {
      // This n makes the threshold exactly seed 42's second draw (0x7b47f409).
      const n = 0x100000000 - 0x7b47f409;
      expect(_ints(Rng(42), n, 3), [480507584, 2068313097, 895821625]);
    });

    test('n = 2^32 returns the raw output', () {
      expect(_ints(Rng(42), 0x100000000, 6), _seed42);
    });

    test('throws a RangeError for n outside 1..2^32', () {
      final rng = Rng(42);
      expect(() => rng.nextInt(0), throwsRangeError);
      expect(() => rng.nextInt(-1), throwsRangeError);
      expect(() => rng.nextInt(0x100000001), throwsRangeError);
    });
  });

  group('shuffle', () {
    test('52 items, seed 0', () {
      expect(_shuffled(0), [
        25, 8, 30, 1, 9, 34, 32, 20, 4, 48, 45, 26, 5, 39, 29, 13, 42, 40, //
        0, 50, 12, 22, 46, 49, 16, 19, 7, 21, 15, 11, 35, 33, 36, 2, 3, 17,
        6, 28, 37, 10, 18, 24, 27, 51, 31, 38, 47, 43, 41, 44, 14, 23,
      ]);
    });

    test('52 items, seed 42', () {
      expect(_shuffled(42), [
        4, 15, 13, 5, 3, 20, 22, 8, 51, 49, 47, 26, 50, 28, 31, 33, 42, 40, //
        38, 34, 21, 37, 35, 12, 10, 41, 7, 44, 17, 1, 45, 16, 9, 36, 23, 6,
        0, 29, 19, 48, 25, 18, 32, 2, 46, 11, 30, 43, 14, 24, 39, 27,
      ]);
    });

    test('52 items, seed 4711', () {
      expect(_shuffled(4711), [
        48, 0, 26, 36, 7, 27, 50, 16, 24, 51, 23, 4, 15, 17, 25, 44, 22, 31, //
        12, 45, 18, 14, 38, 30, 29, 37, 28, 9, 1, 40, 2, 3, 35, 46, 19, 8,
        49, 33, 13, 39, 43, 32, 21, 5, 20, 42, 10, 41, 11, 34, 47, 6,
      ]);
    });

    test('an empty list stays empty and takes no draws', () {
      final rng = Rng(42);
      final items = <int>[];
      rng.shuffle(items);
      expect(items, isEmpty);
      expect(rng.nextUint32(), _seed42[0]);
    });

    test('one item stays put and takes no draws', () {
      final rng = Rng(42);
      final items = ['only'];
      rng.shuffle(items);
      expect(items, ['only']);
      expect(rng.nextUint32(), _seed42[0]);
    });
  });
}
