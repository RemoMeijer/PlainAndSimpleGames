import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:plainsimplegames/app.dart';
import 'package:plainsimplegames/platform/storage.dart';

void main() {
  testWidgets('the app starts on the home screen', (tester) async {
    final storage = AppStorage(
      Directory.systemTemp.createTempSync('home_test'),
    );
    addTearDown(() => storage.directory.deleteSync(recursive: true));

    await tester.pumpWidget(PlainSimpleGamesApp(storage: storage));
    await tester.pumpAndSettle();

    expect(find.text('Plain & Simple Games'), findsOneWidget);
    expect(
      find.textContaining('No ads. No tracking. No network.'),
      findsOneWidget,
    );
  });
}
