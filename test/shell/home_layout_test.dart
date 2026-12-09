import 'dart:io';
import 'dart:ui' show ImageByteFormat;

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:plainsimplegames/platform/storage.dart';
import 'package:plainsimplegames/retro/cover.dart';
import 'package:plainsimplegames/shell/play_button.dart';

import '../session/real_io.dart';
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

  /// A phone held sideways, 800 × 360 under a 24 pt status bar, with [text] scaling and a
  /// camera cutout of [left] on its left.
  Future<void> pumpSideways(
    WidgetTester tester, {
    double text = 1,
    double left = 0,
  }) async {
    tester.platformDispatcher.textScaleFactorTestValue = text;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await pumpPhone(tester);
    tester.view
      ..physicalSize = const Size(800, 360)
      ..padding = FakeViewPadding(top: 24, left: left);
    await tester.pumpAndSettle();
  }

  group('sideways (§7.5)', () {
    // 16 below the status bar and 32 above the bottom.
    const coverHeight = 360 - 24 - 16 - 32.0;

    testWidgets('the cover and Play stand side by side', (tester) async {
      await pumpSideways(tester);
      expect(tester.takeException(), isNull);
      final cover = tester.getRect(find.byType(RetroCover).first);
      expect(cover.top, 24 + 16, reason: 'cover');
      expect(cover.height, coverHeight, reason: 'cover');
      expect(cover.center.dx, 200, reason: 'cover in the left half');
      final play = tester.getRect(find.byType(PlayButton));
      expect(play.size, const Size(290, 62), reason: 'Play');
      expect(play.center.dx, 600, reason: 'Play in the right half');
      expect(
        tester.getRect(find.text('PLAIN & SIMPLE')).bottom,
        lessThan(play.top),
        reason: 'the wordmark above Play',
      );
    });

    testWidgets('at 2x text nothing overflows or leaves the screen', (
      tester,
    ) async {
      await pumpSideways(tester, text: 2);
      expect(tester.takeException(), isNull);
      expect(tester.getRect(find.byType(RetroCover).first).height, coverHeight);
      // The column shrinks rather than run off the screen, but only a little.
      expect(
        tester.getRect(find.byType(PlayButton)).height,
        greaterThanOrEqualTo(62 * 0.95),
      );
      for (final text in [
        'PLAIN & SIMPLE',
        'PLAY',
        'ABOUT',
        'NO ADS · NO TRACKING · NO NETWORK',
      ]) {
        final rect = tester.getRect(find.text(text));
        expect(rect.top, greaterThanOrEqualTo(24), reason: text);
        expect(rect.bottom, lessThanOrEqualTo(360), reason: text);
      }
    });

    testWidgets('Play opens the game', (tester) async {
      await pumpSideways(tester);
      await tester.tap(find.byType(PlayButton));
      await tester.pump(const Duration(milliseconds: 110));
      await tester.pumpAndSettle();
      await pumpUntil(
        tester,
        () =>
            find.text('One screen').evaluate().isNotEmpty &&
            File('${storage.directory.path}/saves/klondike.json').existsSync(),
      );
    });

    testWidgets('turning the phone keeps the page', (tester) async {
      await pumpPhone(tester);
      await tester.drag(find.byType(PageView), const Offset(-300, 0));
      await tester.pumpAndSettle();
      expect(find.text('TWO'), findsOneWidget);
      for (final size in [const Size(800, 360), const Size(390, 844)]) {
        tester.view.physicalSize = size;
        await tester.pumpAndSettle();
        expect(find.text('TWO'), findsOneWidget, reason: '$size');
        expect(find.text('ONE'), findsNothing, reason: '$size');
        expect(
          find.bySemanticsLabel('Play Two'),
          findsOneWidget,
          reason: '$size',
        );
      }
    });

    testWidgets('a dragged cover never shows under the right half', (
      tester,
    ) async {
      await pumpSideways(tester);
      // Left of the wordmark, where the next cover lies 60 pt into a drag unless the pager clips.
      const spot = Offset(480, 70);
      // The whole screen as painted, read at [spot].
      Future<int?> pixel() => tester.runAsync(() async {
        final image = await captureImage(tester.binding.rootElement!);
        final bytes = await image.toByteData(format: ImageByteFormat.rawRgba);
        return bytes!.getUint32(
          (spot.dy.round() * image.width + spot.dx.round()) * 4,
        );
      });

      final before = await pixel();
      final drag = await tester.startGesture(const Offset(200, 180));
      for (var i = 0; i < 10; i++) {
        await drag.moveBy(const Offset(-10, 0));
        await tester.pump(const Duration(milliseconds: 16));
      }
      expect(
        tester.getRect(find.byType(RetroCover).last).left,
        lessThan(spot.dx - 40),
        reason: 'the next cover has slid over the spot',
      );
      expect(await pixel(), before);
      await drag.up();
      await tester.pumpAndSettle();
    });

    testWidgets(
      'a cover slides off the screen through a cutout, not cut at it',
      (tester) async {
        await pumpSideways(tester, left: 48);
        // The whole screen as painted, read at [at].
        Future<int?> pixel(Offset at) => tester.runAsync(() async {
          final image = await captureImage(tester.binding.rootElement!);
          final bytes = await image.toByteData(format: ImageByteFormat.rawRgba);
          return bytes!.getUint32(
            (at.dy.round() * image.width + at.dx.round()) * 4,
          );
        });

        final drag = await tester.startGesture(const Offset(236, 180));
        for (var i = 0; i < 16; i++) {
          await drag.moveBy(const Offset(-10, 0));
          await tester.pump(const Duration(milliseconds: 16));
        }
        expect(
          tester.getRect(find.byType(RetroCover).first).left,
          lessThan(20),
          reason: 'the first cover reaches into the cutout strip',
        );
        // Inside the cutout's strip (x < 48) the cover looks as it does just outside it, give
        // or take the paper grain.
        final inside = (await pixel(const Offset(30, 60)))!;
        final outside = (await pixel(const Offset(55, 60)))!;
        for (final shift in [8, 16, 24]) {
          expect(
            ((inside >> shift) & 0xFF) - ((outside >> shift) & 0xFF),
            inInclusiveRange(-12, 12),
            reason: 'channel at bit $shift',
          );
        }
        await drag.up();
        await tester.pumpAndSettle();
      },
    );
    testWidgets('a camera cutout on the side stays clear', (tester) async {
      await pumpSideways(tester, left: 48);
      expect(
        tester.getRect(find.byType(RetroCover).first).center.dx,
        48 + (800 - 48) / 4,
      );
    });

    testWidgets('a tablet held upright stays upright', (tester) async {
      await pumpPhone(tester);
      tester.view.physicalSize = const Size(768, 1024);
      await tester.pumpAndSettle();
      final cover = tester.getRect(find.byType(RetroCover).first);
      final play = tester.getRect(find.byType(PlayButton));
      expect(play.top, greaterThan(cover.bottom));
    });
  });

  testWidgets('the other page dots are faded', (tester) async {
    await pumpPhone(tester);
    final opacities = tester
        .widgetList<AnimatedOpacity>(find.byType(AnimatedOpacity))
        .map((dot) => dot.opacity);
    expect(opacities, [1, 0.6]);
  });
}
