import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:plainsimplegames/platform/storage.dart';
import 'package:plainsimplegames/retro/cover.dart';
import 'package:plainsimplegames/shell/play_button.dart';

import 'home_harness.dart';

void main() {
  late AppStorage storage;

  // The real font, so text takes the room it takes on a phone (the test font is wider).
  setUpAll(() async {
    final font = File('assets/fonts/Nunito-Latin.ttf').readAsBytesSync();
    await (FontLoader(
      'Nunito',
    )..addFont(Future.value(ByteData.sublistView(font)))).load();
  });

  setUp(() {
    storage = AppStorage(Directory.systemTemp.createTempSync('home_layout'));
  });

  tearDown(() => storage.directory.deleteSync(recursive: true));

  Future<void> pumpPhone(WidgetTester tester) => pumpHome(
    tester,
    storage,
    games: [fakeEntry('One'), fakeEntry('Two')],
    top: 47,
    bottom: 34,
  );

  testWidgets("at 390 × 844 everything is where the sheet's §7.1 puts it", (
    tester,
  ) async {
    await pumpPhone(tester);

    final dot = tester.getRect(
      find.byWidgetPredicate(
        (widget) =>
            widget is Container &&
            widget.decoration is BoxDecoration &&
            (widget.decoration! as BoxDecoration).shape == BoxShape.circle,
      ),
    );
    expect(dot, const Rect.fromLTWH(184, 58, 22, 22), reason: 'wordmark dot');

    expect(
      tester.getRect(find.byType(PageView)),
      const Rect.fromLTWH(0, 128, 390, 470),
      reason: 'pager',
    );
    expect(
      tester.getRect(find.byType(RetroCover).first),
      const Rect.fromLTWH(50, 150, 290, 400),
      reason: 'cover',
    );

    final dots = tester
        .widgetList<AnimatedContainer>(find.byType(AnimatedContainer))
        .map((dot) => tester.getRect(find.byWidget(dot)))
        .toList();
    expect(dots.map((dot) => (dot.top, dot.height)), everyElement((614, 8)));
    expect(dots.first.width, 24, reason: 'the current dot');
    expect(dots.last.left - dots.first.right, 8, reason: 'dot spacing');

    expect(
      tester.getRect(find.byType(PlayButton)),
      const Rect.fromLTWH(50, 660, 290, 62),
      reason: 'Play',
    );

    final footer = tester.getRect(
      find.text('NO ADS · NO TRACKING · NO NETWORK'),
    );
    expect(footer.top, 722 + 75, reason: 'footer, 75 below Play');
    // The text's box ends with one letter's tracking, which the letters don't show.
    expect(footer.center.dx - 9.5 * 0.3 / 2, closeTo(195, 0.5));
  });

  testWidgets('the other page dots are faded', (tester) async {
    await pumpPhone(tester);
    final opacities = tester
        .widgetList<AnimatedOpacity>(find.byType(AnimatedOpacity))
        .map((dot) => dot.opacity);
    expect(opacities, [1, 0.6]);
  });
}
