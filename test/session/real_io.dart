import 'package:flutter_test/flutter_test.dart';

/// Pumps until [done] is true, letting real file I/O run in between.
///
/// A widget test runs in a fake-async zone. File I/O started there finishes on the real event
/// loop, but the code awaiting it resumes only when the fake zone's microtasks run, which `pump`
/// does. So each pass gives the real event loop a moment, then pumps; a save or load takes a
/// few dozen passes.
Future<void> pumpUntil(WidgetTester tester, bool Function() done) async {
  for (var pass = 0; pass < 1000 && !done(); pass++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 1)),
    );
    await tester.pump();
  }
  expect(done(), isTrue, reason: 'the file I/O did not finish');
}
