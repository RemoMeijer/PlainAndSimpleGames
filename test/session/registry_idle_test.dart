import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:plainsimplegames/l10n/app_localizations.dart';
import 'package:plainsimplegames/platform/storage.dart';
import 'package:plainsimplegames/registry.dart';
import 'package:plainsimplegames/session/settings.dart';
import 'package:plainsimplegames/session/sound_effects.dart';
import 'package:plainsimplegames/session/stats.dart';

import '../platform/fake_sound.dart';
import 'real_io.dart';

/// docs/look.md §15.4 and docs/ARCHITECTURE.md R6: nothing ticks while the player does nothing. Every
/// game of the registry is opened the way the app opens it, so a new game is checked without
/// anyone remembering to add a test.
void main() {
  for (final entry in [...games, ...debugGames]) {
    testWidgets('${entry.id} repaints nothing while idle', (tester) async {
      tester.view
        ..physicalSize = const Size(390, 844)
        ..devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final storage = AppStorage(
        Directory.systemTemp.createTempSync('registry_idle'),
      );
      addTearDown(() => storage.directory.deleteSync(recursive: true));
      final settings = (await tester.runAsync(
        () => SettingsController.load(storage),
      ))!;
      final stats = (await tester.runAsync(
        () => StatsController.load(storage),
      ))!;

      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: entry.open(
            storage,
            settings,
            stats,
            SoundEffects(settings, FakeSound()),
          ),
        ),
      );
      // The new deal is saved once the screen shows.
      final save = File('${storage.directory.path}/saves/${entry.id}.json');
      await pumpUntil(tester, save.existsSync);
      await _settle(tester);
      _expectIdle(tester, 'after the deal');
      // A timer that starts an animation later must not slip through.
      await tester.pump(const Duration(seconds: 30));
      _expectIdle(tester, '30 s after the deal');

      // There is no generic way to find a legal move through the erased entry type, so tap a
      // grid over the table: selections, stock draws and the like all start from a tap.
      final size = tester.view.physicalSize;
      for (final fy in [0.15, 0.4, 0.7]) {
        for (final fx in [0.15, 0.5, 0.85]) {
          await tester.tapAt(Offset(size.width * fx, size.height * fy));
          await tester.pump(const Duration(milliseconds: 120));
        }
      }
      await _settle(tester);
      _expectIdle(tester, 'after some taps');
      await tester.pump(const Duration(seconds: 30));
      _expectIdle(tester, '30 s after some taps');
    });
  }
}

/// Pumps a bounded time (10 s) rather than `pumpAndSettle`, so a ticker that never stops fails
/// in [_expectIdle] with its own message instead of as a settle timeout.
Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 100; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

void _expectIdle(WidgetTester tester, String when) {
  expect(
    tester.binding.transientCallbackCount,
    0,
    reason: 'a ticker or animation is still running $when',
  );
  expect(
    tester.binding.hasScheduledFrame,
    isFalse,
    reason: 'a frame is scheduled $when',
  );
}
