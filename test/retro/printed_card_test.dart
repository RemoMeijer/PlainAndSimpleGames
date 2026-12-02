import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plainsimplegames/retro/colors.dart';
import 'package:plainsimplegames/retro/printed_card.dart';

void main() {
  const light = RetroColors.light;

  test('it repaints when the colours or the radius change', () {
    final painter = PrintedCardPainter(light, radius: 10);
    expect(
      painter.shouldRepaint(PrintedCardPainter(light, radius: 10)),
      isFalse,
    );
    expect(
      painter.shouldRepaint(PrintedCardPainter(light, radius: 12)),
      isTrue,
    );
    expect(
      painter.shouldRepaint(PrintedCardPainter(RetroColors.night, radius: 10)),
      isTrue,
    );
  });

  test('it paints without error', () {
    final recorder = ui.PictureRecorder();
    PrintedCardPainter(
      light,
      radius: 10,
    ).paint(Canvas(recorder), const Size(100, 140));
    recorder.endRecording().dispose();
  });
}
