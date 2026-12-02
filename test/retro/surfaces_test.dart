import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plainsimplegames/retro/background.dart';
import 'package:plainsimplegames/retro/colors.dart';
import 'package:plainsimplegames/retro/grain.dart';
import 'package:plainsimplegames/retro/slot.dart';
import 'package:plainsimplegames/retro/surface.dart';

/// Paints into an image and returns a reader for its straight RGBA pixels.
Future<Color Function(int x, int y)> render(
  Size size,
  void Function(Canvas canvas) paint,
) async {
  final recorder = ui.PictureRecorder();
  paint(Canvas(recorder));
  final image = await recorder.endRecording().toImage(
    size.width.ceil(),
    size.height.ceil(),
  );
  final bytes = (await image.toByteData(
    format: ui.ImageByteFormat.rawStraightRgba,
  ))!;
  return (int x, int y) {
    final i = (y * image.width + x) * 4;
    return Color.fromARGB(
      bytes.getUint8(i + 3),
      bytes.getUint8(i),
      bytes.getUint8(i + 1),
      bytes.getUint8(i + 2),
    );
  };
}

double distance(Color a, Color b) =>
    (a.r - b.r).abs() + (a.g - b.g).abs() + (a.b - b.b).abs();

/// Whether [pixel] is nearer to [near] than to [far]: robust against the grain on top.
bool nearer(Color pixel, Color near, Color far) =>
    distance(pixel, near) < distance(pixel, far);

/// [circle] differs from [plain] as [print] differs from [base].
void expectPrinted(Color circle, Color plain, Color print, Color base) {
  for (final (a, b, c, d) in [
    (circle.r, plain.r, print.r, base.r),
    (circle.g, plain.g, print.g, base.g),
    (circle.b, plain.b, print.b, base.b),
  ]) {
    expect(a - b, closeTo(c - d, 2.5 / 255));
  }
}

/// Equal to [expected] up to the faint grain on top.
Matcher isNear(Color expected) => predicate<Color>(
  (actual) => distance(actual, expected) < 0.25,
  'within the grain of $expected',
);

const themes = {'light': RetroColors.light, 'night': RetroColors.night};

void main() {
  group('grain (look.md §4.3)', () {
    test('the tile is 160 × 160, seeded and faint', () {
      final pixels = RetroGrain.pixels();
      expect(pixels, hasLength(160 * 160 * 4));
      expect(RetroGrain.pixels(), pixels, reason: 'the same on every run');
      var dark = 0;
      var visible = 0;
      var maxAlpha = 0;
      for (var i = 0; i < pixels.length; i += 4) {
        final alpha = pixels[i + 3];
        maxAlpha = alpha > maxAlpha ? alpha : maxAlpha;
        if (alpha <= 4) continue;
        visible++;
        // Premultiplied: a dark pixel's colour is well under its alpha.
        if (pixels[i] < alpha * 0.5) dark++;
      }
      expect(maxAlpha, inInclusiveRange(12, 25), reason: 'felt, not seen');
      // 55 % dark (alpha up to 15) against light (up to 12), counting alphas above 4.
      expect(dark / visible, closeTo(0.58, 0.04));
    });

    test('the tile image is built once and then paints as a shader', () async {
      final tile = RetroGrain.tile;
      while (tile.value == null) {
        await Future<void>.delayed(const Duration(milliseconds: 5));
      }
      expect(tile.value!.width, 160);
      expect(tile.value!.height, 160);
      expect(RetroGrain.tile.value, same(tile.value));
      expect(RetroGrain.paint!.shader, isA<ui.ImageShader>());
    });
  });

  group('edge strip (look.md §4.1, §10.6)', () {
    const face = Color(0xFFFF0000);
    const edge = Color(0xFF0000FF);
    const table = Color(0xFFFFFFFF);
    final surface = SurfacePaints(
      face: face,
      edge: edge,
      edgeHeight: 3,
      resting: const [],
    );
    final rest = RRect.fromLTRBR(4, 4, 36, 24, const Radius.circular(6));

    Future<Color Function(int, int)> pressed(double press) =>
        render(const Size(40, 40), (canvas) {
          canvas.drawColor(table, BlendMode.src);
          surface.paint(canvas, rest, press: press);
        });

    test('at rest the strip shows below the face', () async {
      final pixel = await pressed(0);
      expect(pixel(20, 5), isNear(face));
      expect(pixel(20, 25), isNear(edge));
      expect(pixel(20, 28), isNear(table));
    });

    test('half pressed the face has moved down onto a thinner strip', () async {
      final pixel = await pressed(.5);
      expect(pixel(20, 4), isNear(table));
      expect(pixel(20, 24), isNear(face));
      expect(pixel(20, 26), isNear(edge));
    });

    test(
      'fully pressed the strip is gone and the face sits where it was',
      () async {
        final pixel = await pressed(1);
        expect(pixel(20, 5), isNear(table));
        expect(pixel(20, 26), isNear(face));
        expect(pixel(20, 27), isNear(table));
      },
    );

    test('the soft shadow falls below in the shadow colour', () async {
      final shadowed = SurfacePaints(
        face: face,
        edge: edge,
        edgeHeight: 3,
        resting: const [
          BoxShadow(
            color: Color(0xFF000000),
            offset: Offset(0, 6),
            blurRadius: 4,
          ),
        ],
      );
      final pixel = await render(const Size(40, 40), (canvas) {
        canvas.drawColor(table, BlendMode.src);
        shadowed.paint(canvas, rest);
      });
      expect(pixel(20, 28).r, lessThan(0.6), reason: 'dark under the strip');
      expect(pixel(20, 0), isNear(table), reason: 'nothing above the face');
    });

    test(
      'lifted, the shadow turns into the lifted one; the face stays put',
      () async {
        final lifting = SurfacePaints(
          face: face,
          edge: edge,
          edgeHeight: 3,
          resting: const [],
          lifted: const [
            BoxShadow(
              color: Color(0xFF000000),
              offset: Offset(0, 10),
              blurRadius: 2,
            ),
          ],
        );
        Future<Color Function(int, int)> at(double lift) =>
            render(const Size(40, 40), (canvas) {
              canvas.drawColor(table, BlendMode.src);
              lifting.paint(canvas, rest, lift: lift);
            });
        final resting = await at(0);
        final lifted = await at(1);
        expect(resting(20, 31), isNear(table));
        expect(lifted(20, 31).r, lessThan(0.6), reason: 'the lifted shadow');
        expect(lifted(20, 5), isNear(face));
        expect(lifted(20, 25), isNear(edge));
      },
    );
  });

  for (final MapEntry(key: name, value: colors) in themes.entries) {
    group('$name background (look.md §4.4)', () {
      // Each circle pixel is compared with a plain pixel a whole number of 160 pt grain tiles
      // away, so the grain cancels out and only the printed colour remains.
      test('home: bg with two bg-print circles', () async {
        final pixel = await render(const Size(390, 844), (canvas) {
          BackgroundPainter.home(colors).paint(canvas, const Size(390, 844));
        });
        expectPrinted(pixel(30, 680), pixel(30, 40), colors.bgPrint, colors.bg);
        expectPrinted(
          pixel(355, 40),
          pixel(195, 40),
          colors.bgPrint,
          colors.bg,
        );
      });

      test('table: two print circles below the top bar, scaled', () async {
        const size = Size(780, 1688);
        final pixel = await render(size, (canvas) {
          BackgroundPainter.table(colors).paint(canvas, size);
        });
        // The centres at twice the 390 pt width: (60, 78 + 1220) and (720, 78 + 550).
        expectPrinted(
          pixel(60, 1298),
          pixel(60, 338),
          colors.tablePrint,
          colors.table,
        );
        expectPrinted(
          pixel(720, 628),
          pixel(720, 148),
          colors.tablePrint2,
          colors.table,
        );
      });
    });

    // Two card sizes: the 48 pt card of a 390 pt screen and a larger one.
    for (final size in const [Size(48, 68), Size(72, 102)]) {
      group('$name slot at ${size.width.round()} pt (look.md §4.2, §8.2)', () {
        final (w, h) = (size.width.round(), size.height.round());
        Future<Color Function(int, int)> slot(SlotMark mark) =>
            render(size, (canvas) {
              SlotPainter(colors: colors, mark: mark).paint(canvas, size);
            });

        test(
          'a hollow: darker at the top inside, a light rim at the bottom',
          () async {
            final pixel = await slot(SlotMark.ring);
            final middle = pixel(w ~/ 4, h ~/ 2);
            expect(nearer(middle, colors.slot, colors.slotMark), isTrue);
            expect(
              pixel(w ~/ 4, 0).computeLuminance(),
              lessThan(middle.computeLuminance()),
            );
            expect(
              pixel(w ~/ 4, h - 1).computeLuminance(),
              greaterThan(middle.computeLuminance()),
            );
            expect(pixel(0, 0).a, lessThan(0.5), reason: 'rounded corners');
          },
        );

        for (final (label, mark) in [
          ('recycle', SlotMark.recycle),
          ('ring', SlotMark.ring),
          (
            'shape',
            SlotMark.shape(
              Path()..addOval(const Rect.fromLTWH(10, 10, 80, 80)),
            ),
          ),
          ('letter', const SlotMark.letter('K')),
        ]) {
          test('the $label mark is drawn faintly in slot-mark', () async {
            final pixel = await slot(mark);
            var marked = 0;
            for (var y = h * 3 ~/ 10; y < h * 7 ~/ 10; y++) {
              for (var x = w ~/ 5; x < w * 4 ~/ 5; x++) {
                if (nearer(pixel(x, y), colors.slotMark, colors.slot)) {
                  marked++;
                }
              }
            }
            expect(marked, greaterThan(10 * w ~/ 48));
          });
        }
      });
    }
  }

  test('painters repaint only when their tokens or content change', () {
    const light = RetroColors.light;
    expect(
      BackgroundPainter.home(light)
          .shouldRepaint(BackgroundPainter.home(light)),
      isFalse,
    );
    expect(
      BackgroundPainter.home(light)
          .shouldRepaint(BackgroundPainter.table(light)),
      isTrue,
    );
    expect(
      BackgroundPainter.table(light)
          .shouldRepaint(BackgroundPainter.table(RetroColors.night)),
      isTrue,
    );

    final club = Path();
    SlotPainter slot(SlotMark mark, [RetroColors colors = light]) =>
        SlotPainter(colors: colors, mark: mark);
    expect(slot(SlotMark.ring).shouldRepaint(slot(SlotMark.ring)), isFalse);
    expect(
      slot(SlotMark.shape(club)).shouldRepaint(slot(SlotMark.shape(club))),
      isFalse,
    );
    expect(
      slot(const SlotMark.letter('K'))
          .shouldRepaint(slot(const SlotMark.letter('K'))),
      isFalse,
    );
    expect(
      slot(SlotMark.shape(club)).shouldRepaint(slot(SlotMark.shape(Path()))),
      isTrue,
    );
    expect(slot(SlotMark.ring).shouldRepaint(slot(SlotMark.recycle)), isTrue);
    expect(
      slot(SlotMark.ring).shouldRepaint(slot(SlotMark.ring, RetroColors.night)),
      isTrue,
    );
  });
}
