import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:plainsimplegames/main.dart';
import 'package:plainsimplegames/shell/home_screen.dart';

void main() {
  testWidgets('storage that cannot be opened gives an error page, reported', (
    tester,
  ) async {
    final reported = <FlutterErrorDetails>[];
    final previous = FlutterError.onError;
    FlutterError.onError = reported.add;
    addTearDown(() => FlutterError.onError = previous);

    final app = await buildApp(open: () => throw StateError('no channel'));
    await tester.pumpWidget(app);
    await tester.pumpAndSettle();

    expect(find.textContaining('could not open its storage'), findsOneWidget);
    expect(find.byType(HomeScreen), findsNothing);
    expect(reported, hasLength(1));
    expect(reported.single.exception, isA<StateError>());
  });
}
