import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' show MaterialApp;
import 'package:plainsimplegames/session/screen_space.dart';
import 'package:plainsimplegames/shell/large_screen_scale.dart';

void main() {
  for (final (name, screen) in [
    ('a phone', const Size(400, 800)),
    ('a tablet, drawn bigger', const Size(800, 1280)),
  ]) {
    testWidgets('inGestureZone on $name: only the strips at the sides', (
      tester,
    ) async {
      tester.view
        ..physicalSize = screen
        ..devicePixelRatio = 1
        ..systemGestureInsets = const FakeViewPadding(left: 20, right: 30);
      addTearDown(tester.view.reset);
      late BuildContext inside;
      await tester.pumpWidget(
        MaterialApp(
          builder: (context, child) => LargeScreenScale(child: child!),
          home: Builder(
            builder: (context) {
              inside = context;
              return const SizedBox();
            },
          ),
        ),
      );
      bool zone(double x) => inGestureZone(inside, Offset(x, 5));
      expect(zone(19), isTrue);
      expect(zone(21), isFalse);
      expect(zone(screen.width - 31), isFalse);
      expect(zone(screen.width - 29), isTrue);
    });
  }
}
