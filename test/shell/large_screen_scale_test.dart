import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:plainsimplegames/shell/large_screen_scale.dart';

void main() {
  test('phones stay as they are; tablets grow up to 1.3×', () {
    expect(largeScreenScale(360), 1);
    expect(largeScreenScale(460), 1);
    expect(largeScreenScale(552), closeTo(1.2, 1e-9));
    expect(largeScreenScale(600), maxLargeScreenScale);
    expect(largeScreenScale(800), maxLargeScreenScale);
  });

  /// Shows [LargeScreenScale] on a screen of [size] dp with a 24 dp status bar, holding a
  /// button; returns the MediaQuery the screens inside see and a tap counter.
  Future<(MediaQueryData, int Function())> pump(
    WidgetTester tester,
    Size size,
  ) async {
    tester.view
      ..physicalSize = size * 2
      ..devicePixelRatio = 2
      ..padding = const FakeViewPadding(top: 48);
    addTearDown(tester.view.reset);
    late MediaQueryData inside;
    var taps = 0;
    await tester.pumpWidget(
      MaterialApp(
        builder: (context, child) => LargeScreenScale(child: child!),
        home: Builder(
          builder: (context) {
            inside = MediaQuery.of(context);
            return Align(
              alignment: Alignment.bottomRight,
              child: TextButton(
                onPressed: () => taps++,
                child: const Text('Go'),
              ),
            );
          },
        ),
      ),
    );
    return (inside, () => taps);
  }

  testWidgets('on a phone the screens see the real screen', (tester) async {
    final (media, _) = await pump(tester, const Size(411, 731));
    expect(media.size, const Size(411, 731));
    expect(media.devicePixelRatio, 2);
    expect(media.padding.top, 24);
  });

  testWidgets(
    'on a tablet the screens see a smaller screen drawn bigger, and taps still land',
    (tester) async {
      final (media, taps) = await pump(tester, const Size(1280, 800));
      expect(media.size.width, closeTo(1280 / 1.3, 1e-9));
      expect(media.size.height, closeTo(800 / 1.3, 1e-9));
      expect(media.devicePixelRatio, closeTo(2.6, 1e-9));
      expect(media.padding.top, closeTo(24 / 1.3, 1e-9));

      // The button, laid out in the bottom right of the smaller screen, is drawn in the bottom
      // right of the real one, 1.3× its size.
      final button = tester.getRect(find.byType(TextButton));
      expect(button.right, closeTo(1280, 0.01));
      expect(button.bottom, closeTo(800, 0.01));
      expect(
        tester.renderObject<RenderBox>(find.byType(TextButton)).size.height *
            1.3,
        closeTo(button.height, 0.01),
      );

      await tester.tap(find.text('Go'));
      expect(taps(), 1);
    },
  );
}
