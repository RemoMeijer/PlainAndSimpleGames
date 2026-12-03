/// How many deal numbers there are: a deal number is a uint32, so it is below this.
const seedCount = 1 << 32;

/// The one source of randomness for deals: our own PCG32, so a deal number gives the same deal
/// on every device and every SDK version (docs/ARCHITECTURE.md §5). `dart:math` is not used because
/// its output may change between SDK releases.
///
/// The output is frozen forever by the test vectors in `test/engine/rng_test.dart`.
///
/// This is PCG-XSH-RR 64/32 (`pcg32` from the PCG reference, pcg-random.org). The arithmetic
/// relies on native Dart `int`s: 64-bit, wrapping mod 2^64 on `+` and `*`, which is exactly the
/// reference's uint64 arithmetic. It is not correct when compiled to JavaScript.
final class Rng {
  /// Seeds exactly like the reference `pcg32_srandom_r(rng, seed, 54)`.
  ///
  /// [seed] is the deal number, a uint32: higher bits are ignored. The stream is fixed at 54 on
  /// purpose: it is the stream of PCG's `pcg32-demo`, so `Rng(42)` reproduces that demo's
  /// published output, an external check on this code.
  Rng(int seed) {
    nextUint32();
    _state += seed & _mask32;
    nextUint32();
  }

  static const _mask32 = 0xFFFFFFFF;
  static const _two32 = 0x100000000;
  static const _multiplier = 6364136223846793005;
  static const _stream = 54;
  static const _increment = (_stream << 1) | 1;

  int _state = 0;

  /// The next raw output, uniform in [0, 2^32).
  int nextUint32() {
    final old = _state;
    _state = old * _multiplier + _increment;
    final xorShifted = (((old >>> 18) ^ old) >>> 27) & _mask32;
    final rotation = old >>> 59;
    return ((xorShifted >>> rotation) | (xorShifted << ((-rotation) & 31))) &
        _mask32;
  }

  /// A uniform int in [0, n), for 1 <= n <= 2^32.
  ///
  /// Uses rejection like the reference `pcg32_boundedrand_r`: draws below
  /// `threshold = 2^32 mod n` are thrown away, so every result is equally likely. Always takes at
  /// least one draw, also for n = 1.
  int nextInt(int n) {
    if (n < 1 || n > _two32) throw RangeError.range(n, 1, _two32, 'n');
    final threshold = (_two32 - n) % n;
    while (true) {
      final draw = nextUint32();
      if (draw >= threshold) return draw % n;
    }
  }

  /// Shuffles [items] in place with Fisher–Yates, from the last position down to the second.
  void shuffle<T>(List<T> items) {
    for (var i = items.length - 1; i > 0; i--) {
      final j = nextInt(i + 1);
      final item = items[i];
      items[i] = items[j];
      items[j] = item;
    }
  }
}
