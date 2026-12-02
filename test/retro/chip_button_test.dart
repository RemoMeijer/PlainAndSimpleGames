import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plainsimplegames/retro/chip_button.dart';
import 'package:plainsimplegames/retro/colors.dart';
import 'package:plainsimplegames/retro/shape.dart';

Widget host(
  Widget chip, {
  Brightness brightness = Brightness.light,
  bool disableAnimations = false,
}) => MediaQuery(
  data: MediaQueryData(
    platformBrightness: brightness,
    disableAnimations: disableAnimations,
  ),
  child: Directionality(
    textDirection: TextDirection.ltr,
    child: Center(
      // Room below the chip's box for its edge strip, which paints outside it.
      child: RepaintBoundary(
        child: Padding(padding: const EdgeInsets.only(bottom: 12), child: chip),
      ),
    ),
  ),
);

/// How far the chip's face has moved down.
double faceOffset(WidgetTester tester) => tester
    .widget<Transform>(
      find.descendant(
        of: find.byType(RetroChipButton),
        matching: find.byType(Transform),
      ),
    )
    .transform
    .getTranslation()
    .y;

int get runningAnimations => SchedulerBinding.instance.transientCallbackCount;

void main() {
  testWidgets(
    'a label chip upper-cases its label and has its screen-reader label',
    (tester) async {
      final handle = tester.ensureSemantics();
      var taps = 0;
      await tester.pumpWidget(
        host(
          RetroChipButton(
            semanticLabel: 'Undo the last move',
            label: 'Undo',
            icon: const SizedBox(width: 18, height: 18),
            onPressed: () => taps++,
          ),
        ),
      );
      expect(find.text('UNDO'), findsOneWidget);
      expect(
        tester.getSemantics(find.byType(RetroChipButton)),
        matchesSemantics(
          label: 'Undo the last move',
          isButton: true,
          hasEnabledState: true,
          isEnabled: true,
          hasTapAction: true,
        ),
      );
      await tester.tap(find.byType(RetroChipButton));
      await tester.pumpAndSettle();
      expect(taps, 1);
      handle.dispose();
    },
  );

  testWidgets('an icon chip is at least the 44 pt touch target', (
    tester,
  ) async {
    await tester.pumpWidget(
      host(
        RetroChipButton(
          semanticLabel: 'Home',
          icon: const SizedBox(width: 18, height: 18),
          onPressed: () {},
        ),
      ),
    );
    final size = tester.getSize(find.byType(RetroChipButton));
    expect(size.width, greaterThanOrEqualTo(RetroShape.minTouchTarget));
    expect(size.height, greaterThanOrEqualTo(RetroShape.minTouchTarget));
  });

  testWidgets('a press pushes the face onto its edge, springs back, and leaves '
      'nothing ticking', (tester) async {
    await tester.pumpWidget(
      host(
        RetroChipButton(semanticLabel: 'Undo', label: 'Undo', onPressed: () {}),
      ),
    );
    expect(faceOffset(tester), 0);
    expect(runningAnimations, 0, reason: 'idle: no ticker');

    final gesture = await tester.startGesture(
      tester.getCenter(find.byType(RetroChipButton)),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 45));
    expect(faceOffset(tester), inExclusiveRange(0, RetroShape.edgeChip));
    await tester.pump(RetroChipButton.pressDuration);
    expect(faceOffset(tester), RetroShape.edgeChip);
    expect(runningAnimations, 0, reason: 'held: no ticker');

    await gesture.up();
    await tester.pump();
    await tester.pump(RetroChipButton.pressDuration);
    expect(faceOffset(tester), 0);
    expect(
      RetroChipButton.pressDuration.inMilliseconds,
      lessThanOrEqualTo(200),
    );
    // The controller stops on the first frame after its full duration.
    await tester.pump(const Duration(milliseconds: 1));
    expect(runningAnimations, 0, reason: 'done: no ticker');
  });

  testWidgets('with reduced motion the press jumps without animating', (
    tester,
  ) async {
    await tester.pumpWidget(
      host(
        RetroChipButton(semanticLabel: 'Undo', label: 'Undo', onPressed: () {}),
        disableAnimations: true,
      ),
    );
    final gesture = await tester.startGesture(
      tester.getCenter(find.byType(RetroChipButton)),
    );
    await tester.pump();
    expect(faceOffset(tester), RetroShape.edgeChip);
    expect(runningAnimations, 0);
    await gesture.up();
    await tester.pump();
    expect(faceOffset(tester), 0);
    expect(runningAnimations, 0);
  });

  testWidgets('a chip without an action neither presses nor taps', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(
      host(
        const RetroChipButton(
          semanticLabel: 'Undo',
          label: 'Undo',
          onPressed: null,
        ),
      ),
    );
    final gesture = await tester.startGesture(
      tester.getCenter(find.byType(RetroChipButton)),
    );
    await tester.pump(RetroChipButton.pressDuration);
    expect(faceOffset(tester), 0);
    await gesture.up();
    expect(
      tester.getSemantics(find.byType(RetroChipButton)),
      matchesSemantics(label: 'Undo', isButton: true, hasEnabledState: true),
    );
    handle.dispose();
  });

  for (final (brightness, colors) in [
    (Brightness.light, RetroColors.light),
    (Brightness.dark, RetroColors.night),
  ]) {
    for (final accent in [false, true]) {
      final (face, edge) = accent
          ? (colors.accent, colors.accentEdge)
          : (colors.chip, colors.chipEdge);
      testWidgets('a ${accent ? 'accent' : 'paper'} chip in $brightness paints '
          'its face and edge strip', (tester) async {
        await tester.pumpWidget(
          host(
            RetroChipButton(
              semanticLabel: 'Deal again',
              label: 'Deal',
              accent: accent,
              onPressed: () {},
            ),
            brightness: brightness,
          ),
        );
        final boundary = tester.renderObject<RenderRepaintBoundary>(
          find.byType(RepaintBoundary).first,
        );
        final chip = tester.getSize(find.byType(RetroChipButton));
        final bytes = await tester.runAsync(() async {
          final image = await boundary.toImage();
          return image.toByteData(format: ui.ImageByteFormat.rawStraightRgba);
        });
        Color pixel(int x, int y) {
          final i = (y * boundary.size.width.round() + x) * 4;
          return Color.fromARGB(
            255,
            bytes!.getUint8(i),
            bytes.getUint8(i + 1),
            bytes.getUint8(i + 2),
          );
        }

        final onFace = pixel(4, chip.height ~/ 2);
        final onEdge = pixel(chip.width ~/ 2, chip.height.round() + 1);
        expect(_distance(onFace, face), lessThan(0.15), reason: 'grain only');
        expect(_distance(onEdge, edge), lessThan(0.15));
      });
    }
  }
}

double _distance(Color a, Color b) =>
    (a.r - b.r).abs() + (a.g - b.g).abs() + (a.b - b.b).abs();
