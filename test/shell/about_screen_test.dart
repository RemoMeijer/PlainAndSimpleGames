import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:plainsimplegames/platform/storage.dart';
import 'package:plainsimplegames/shell/about_screen.dart';
import 'package:plainsimplegames/retro/colors.dart';
import 'package:plainsimplegames/retro/printed_card.dart';
import 'package:plainsimplegames/shell/font_licence.dart';
import 'package:plainsimplegames/shell/home_screen.dart';

import 'home_harness.dart';

void main() {
  late AppStorage storage;

  setUp(() {
    storage = AppStorage(Directory.systemTemp.createTempSync('about_test'));
  });

  tearDown(() => storage.directory.deleteSync(recursive: true));

  Future<void> openAbout(WidgetTester tester) async {
    await pumpHome(tester, storage);
    await tester.tap(find.text('ABOUT'));
    await tester.pumpAndSettle();
  }

  testWidgets('About opens from home, shows its texts, and back returns home', (
    tester,
  ) async {
    await openAbout(tester);
    expect(find.byType(AboutScreen), findsOneWidget);
    expect(find.text('PLAIN & SIMPLE GAMES'), findsOneWidget);
    expect(
      find.text(
        'No ads, no tracking, no accounts, no network. '
        'Your games and stats stay on this device.',
      ),
      findsOneWidget,
    );
    expect(
      find.text(
        'Free software under the GNU GPL v3 or later, with an App Store '
        'exception.',
      ),
      findsOneWidget,
    );
    expect(
      find.text('https://github.com/RemoMeijer/PlainAndSimpleGames'),
      findsOneWidget,
    );

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byType(AboutScreen), findsNothing);
    expect(find.byType(HomeScreen), findsOneWidget);
  });

  testWidgets('the Close chip returns home', (tester) async {
    await openAbout(tester);
    await tester.tap(find.text('CLOSE'));
    await tester.pumpAndSettle();
    expect(find.byType(AboutScreen), findsNothing);
  });

  testWidgets('the Licences chip opens the licence page', (tester) async {
    await openAbout(tester);
    await tester.tap(find.text('LICENCES'));
    await tester.pumpAndSettle();
    expect(find.byType(LicensePage), findsOneWidget);
  });

  testWidgets('at 2x text on a small landscape phone nothing overflows', (
    tester,
  ) async {
    await openAbout(tester);
    tester.view.physicalSize = const Size(640, 360);
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('LICENCES'), findsOneWidget);
    expect(find.text('CLOSE'), findsOneWidget);
  });

  testWidgets('the licence page lists Nunito', (tester) async {
    registerFontLicence();
    await openAbout(tester);
    await tester.tap(find.text('LICENCES'));
    await tester.pumpAndSettle();
    expect(find.text('Nunito'), findsOneWidget);
  });

  testWidgets('the about page uses the night tokens in a dark system', (
    tester,
  ) async {
    tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
    addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
    await openAbout(tester);
    final painter = tester
        .widgetList<CustomPaint>(find.byType(CustomPaint))
        .map((p) => p.painter)
        .whereType<PrintedCardPainter>()
        .single;
    expect(painter.colors, same(RetroColors.night));
  });
}
