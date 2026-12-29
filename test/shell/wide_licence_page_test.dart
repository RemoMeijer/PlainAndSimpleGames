import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:plainsimplegames/l10n/app_localizations.dart';
import 'package:plainsimplegames/shell/wide_licence_page.dart';

void main() {
  setUp(() {
    LicenseRegistry.reset();
    LicenseRegistry.addLicense(
      () => Stream.fromIterable([
        for (var i = 0; i < 30; i++)
          LicenseEntryWithLineBreaks(['package$i'], 'Text of package $i'),
      ]),
    );
  });
  tearDown(LicenseRegistry.reset);

  Future<void> pump(WidgetTester tester, Size size) async {
    tester.view
      ..physicalSize = size
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      const MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: AppLicencePage(applicationName: 'Plain & Simple Games'),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets(
    'wide: one-row bar, the licence from the top, the name stays put',
    (tester) async {
      await pump(tester, const Size(1280, 800));
      expect(find.byType(LicensePage), findsNothing);

      expect(tester.getSize(find.byType(AppBar).first).height, kToolbarHeight);
      expect(tester.getTopLeft(find.byType(Card)).dy, 0);
      expect(find.text('Text of package 0'), findsOneWidget);

      await tester.drag(find.byType(ListView), const Offset(0, -600));
      await tester.pumpAndSettle();
      expect(find.text('package0'), findsWidgets, reason: 'the card title');
      expect(find.text('Plain & Simple Games'), findsOneWidget);
      expect(find.text('Powered by Flutter'), findsOneWidget);
      final nameTop = tester.getTopLeft(find.text('Plain & Simple Games')).dy;
      expect(nameTop, lessThan(tester.getTopLeft(find.byType(ListView)).dy));

      await tester.tap(find.text('package20'));
      await tester.pumpAndSettle();
      expect(find.text('Text of package 20'), findsOneWidget);
      expect(find.text('Text of package 0'), findsNothing);
    },
  );

  for (final scale in [1.0, 1.5, 2.0]) {
    testWidgets('a sideways phone at ${scale}x text: a later package can be '
        'reached and opened', (tester) async {
      tester.view.padding = const FakeViewPadding(top: 24, bottom: 24);
      tester.platformDispatcher.textScaleFactorTestValue = scale;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await pump(tester, const Size(844, 390));
      expect(tester.takeException(), isNull);
      expect(
        tester.getSize(find.byType(ListView)).height,
        greaterThan(200),
        reason: 'the list has room to be used',
      );

      await tester.scrollUntilVisible(
        find.text('package5'),
        150,
        scrollable: find
            .descendant(
              of: find.byType(ListView),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('package5'));
      await tester.pumpAndSettle();
      expect(find.text('Text of package 5'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('narrow: Flutter\'s own licence page', (tester) async {
    await pump(tester, const Size(800, 600));
    expect(find.byType(LicensePage), findsOneWidget);
  });
}
