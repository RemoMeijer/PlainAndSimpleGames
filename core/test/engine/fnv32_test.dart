import 'package:plainsimplegames_core/engine/fnv32.dart';
import 'package:test/test.dart';

Fnv32 _hashAll(Iterable<int> bytes) {
  var h = const Fnv32();
  for (final b in bytes) {
    h = h.byte(b);
  }
  return h;
}

void main() {
  // Frozen forever: saves store this hash and check it on load. The values come from the
  // published FNV-1a 32-bit vectors and were cross-checked with an independent implementation.
  group('standard vectors', () {
    test('empty input is the offset basis', () {
      expect(const Fnv32().value, 0x811c9dc5);
    });

    test('"a"', () {
      expect(_hashAll('a'.codeUnits).value, 0xe40c292c);
    });

    test('"foobar"', () {
      expect(_hashAll('foobar'.codeUnits).value, 0xbf9cf968);
    });

    test('"hello"', () {
      expect(_hashAll('hello'.codeUnits).value, 0x4f9f2cab);
    });
  });

  group('uint32', () {
    test('equals four bytes, least significant first', () {
      expect(
        const Fnv32().uint32(0x12345678).value,
        const Fnv32().byte(0x78).byte(0x56).byte(0x34).byte(0x12).value,
      );
    });

    test('frozen value for 0x12345678', () {
      expect(const Fnv32().uint32(0x12345678).value, 0xa3649785);
    });

    test('a small value still hashes four bytes', () {
      expect(
        const Fnv32().uint32(1).value,
        const Fnv32().byte(1).byte(0).byte(0).byte(0).value,
      );
    });

    test('ignores everything above the low 32 bits', () {
      expect(
        const Fnv32().uint32(0x1FFFFFFFF).value,
        const Fnv32().uint32(0xFFFFFFFF).value,
      );
    });

    test('a negative value hashes its low 32 bits', () {
      expect(
        const Fnv32().uint32(-1).value,
        const Fnv32().uint32(0xFFFFFFFF).value,
      );
    });
  });

  group('masking', () {
    test('byte uses only the low 8 bits', () {
      expect(const Fnv32().byte(0x1FF).value, const Fnv32().byte(0xFF).value);
      expect(const Fnv32().byte(-1).value, const Fnv32().byte(0xFF).value);
    });

    test('results stay within 32 bits', () {
      var h = const Fnv32();
      for (var i = 0; i < 1000; i++) {
        h = h.uint32(i * 0x9E3779B9).byte(i);
        expect(h.value, inInclusiveRange(0, 0xFFFFFFFF));
      }
    });
  });
}
