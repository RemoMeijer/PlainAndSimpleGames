import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

/// The paper grain laid over every printed surface (docs/look.md §4.3): one 160 × 160 tile,
/// generated in code from a fixed seed, so it is the same on every run and needs no image file.
abstract final class RetroGrain {
  static const size = 160;

  static final _tile = ValueNotifier<ui.Image?>(null);
  static bool _started = false;
  static Paint? _paint;

  /// The tile, null until it is built. Reading it starts the build (a few milliseconds, once).
  /// Painters pass it as their `repaint` listenable, so they show the grain as soon as it exists.
  static ValueListenable<ui.Image?> get tile {
    if (!_started) {
      _started = true;
      ui.decodeImageFromPixels(pixels(), size, size, ui.PixelFormat.rgba8888, (
        image,
      ) {
        _paint = Paint()
          ..shader = ui.ImageShader(
            image,
            TileMode.repeated,
            TileMode.repeated,
            Matrix4.identity().storage,
          );
        _tile.value = image;
      });
    }
    return _tile;
  }

  /// A paint that tiles the grain, or null while it is being built.
  static Paint? get paint {
    tile;
    return _paint;
  }

  /// Paints the grain over [rrect] when it is ready.
  static void paintOver(Canvas canvas, RRect rrect) {
    if (paint case final grain?) canvas.drawRRect(rrect, grain);
  }

  /// The tile's pixels: RGBA, premultiplied alpha, as `decodeImageFromPixels` expects.
  static Uint8List pixels() {
    final random = _Xorshift32(0x5EED);
    // Premultiplied red, green, blue and alpha per pixel, in 0..1.
    final buffer = Float64List(size * size * 4);
    for (var i = 0; i < size * size; i++) {
      final dark = random.next() < 0.55;
      final alpha = random.next() * (dark ? 15 : 12) / 255;
      final channel = (dark ? 60 : 255) / 255 * alpha;
      buffer
        ..[i * 4] = channel
        ..[i * 4 + 1] = channel
        ..[i * 4 + 2] = channel
        ..[i * 4 + 3] = alpha;
    }
    for (var f = 0; f < 26; f++) {
      _fibre(buffer, random);
    }
    final bytes = Uint8List(buffer.length);
    for (var i = 0; i < buffer.length; i++) {
      bytes[i] = (buffer[i] * 255).round();
    }
    return bytes;
  }

  /// One short quadratic curve in rgba(90,60,50,.05), 0.6 px wide: every pixel it crosses gets
  /// the colour once at 0.6 × 5 % (the share of the pixel a 0.6 px line covers). It wraps
  /// round the edges so the tile repeats without seams.
  static void _fibre(Float64List buffer, _Xorshift32 random) {
    final length = 4 + random.next() * 9;
    final angle = random.next() * 2 * math.pi;
    final bend = (random.next() - 0.5) * length * 0.6;
    final start = Offset(random.next() * size, random.next() * size);
    final direction = Offset(math.cos(angle), math.sin(angle));
    final end = start + direction * length;
    final control =
        start +
        direction * (length / 2) +
        Offset(-direction.dy, direction.dx) * bend;
    final crossed = <int>{};
    final steps = (length * 4).ceil();
    for (var s = 0; s <= steps; s++) {
      final t = s / steps;
      final point =
          start * ((1 - t) * (1 - t)) +
          control * (2 * (1 - t) * t) +
          end * (t * t);
      final x = point.dx.floor() % size;
      final y = point.dy.floor() % size;
      crossed.add(y * size + x);
    }
    const alpha = 0.05 * 0.6;
    for (final pixel in crossed) {
      final i = pixel * 4;
      for (final (c, value) in [(0, 90), (1, 60), (2, 50)]) {
        buffer[i + c] = value / 255 * alpha + buffer[i + c] * (1 - alpha);
      }
      buffer[i + 3] = alpha + buffer[i + 3] * (1 - alpha);
    }
  }
}

/// A tiny seeded generator, so the grain never depends on `dart:math` `Random`, whose output may
/// change between SDK releases (docs/ARCHITECTURE.md §5).
class _Xorshift32 {
  _Xorshift32(this._state);

  int _state;

  /// The next value in [0, 1).
  double next() {
    var x = _state;
    x ^= (x << 13) & 0xFFFFFFFF;
    x ^= x >> 17;
    x ^= (x << 5) & 0xFFFFFFFF;
    _state = x;
    return x / 0x100000000;
  }
}
