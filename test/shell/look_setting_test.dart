import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:plainsimplegames/app.dart';
import 'package:plainsimplegames/games/klondike/screen.dart';
import 'package:plainsimplegames/platform/storage.dart';
import 'package:plainsimplegames/retro/chip_button.dart';
import 'package:plainsimplegames/retro/colors.dart';
import 'package:plainsimplegames/session/settings.dart';
import 'package:plainsimplegames/session/sound_effects.dart';
import 'package:plainsimplegames/session/stats.dart';
import 'package:plainsimplegames/shell/home_screen.dart';

import '../games/klondike/harness.dart' show chip;
import '../platform/fake_sound.dart';
import 'home_harness.dart';

Future<void> _openSolitaire(
  WidgetTester tester, {
  Brightness system = Brightness.light,
}) async {
  phone(tester);
  tester.platformDispatcher.platformBrightnessTestValue = system;
  addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
  final storage = AppStorage(Directory.systemTemp.createTempSync('look'));
  addTearDown(() => storage.directory.deleteSync(recursive: true));
  final settings = (await tester.runAsync(
    () => SettingsController.load(storage),
  ))!;
  final stats = (await tester.runAsync(() => StatsController.load(storage)))!;
  await tester.pumpWidget(
    PlainSimpleGamesApp(
      storage: storage,
      settings: settings,
      stats: stats,
      sound: SoundEffects(settings, FakeSound()),
    ),
  );
  await tester.pumpAndSettle();
  await tester.tap(find.bySemanticsLabel('Play Solitaire'));
  await tester.pump(const Duration(milliseconds: 110));
  await tester.pumpAndSettle();
  await tester.runAsync(
    () => Future<void>.delayed(const Duration(milliseconds: 200)),
  );
  await tester.pumpAndSettle();
  await tester.tap(chip('Settings'));
  await tester.pumpAndSettle();
}

RetroColors _table(WidgetTester tester) =>
    RetroColors.of(tester.element(find.byType(KlondikeScreen)));

RetroColors _home(WidgetTester tester) => RetroColors.of(
  tester.element(find.byType(HomeScreen, skipOffstage: false)),
);

void main() {
  testWidgets('Night turns everything to night colours under a light system', (
    tester,
  ) async {
    await _openSolitaire(tester);
    expect(_table(tester), same(RetroColors.light), reason: 'Auto follows');
    await tester.tap(chip('Look: night'));
    await tester.pumpAndSettle();
    expect(_table(tester), same(RetroColors.night));
    expect(_home(tester), same(RetroColors.night));
    expect(
      Theme.of(tester.element(find.byType(KlondikeScreen))).brightness,
      Brightness.dark,
    );
  });

  testWidgets('Day turns everything to day colours under a dark system', (
    tester,
  ) async {
    await _openSolitaire(tester, system: Brightness.dark);
    expect(_table(tester), same(RetroColors.night), reason: 'Auto follows');
    await tester.tap(chip('Look: day'));
    await tester.pumpAndSettle();
    expect(_table(tester), same(RetroColors.light));
    expect(_home(tester), same(RetroColors.light));
    await tester.tap(chip('Look: day'));
    await tester.pumpAndSettle();
    expect(_table(tester), same(RetroColors.night), reason: 'back to Auto');
  });

  testWidgets('Night then Day switches at once; Day again is Auto', (
    tester,
  ) async {
    await _openSolitaire(tester);
    await tester.tap(chip('Look: night'));
    await tester.pumpAndSettle();
    await tester.tap(chip('Look: day'));
    await tester.pumpAndSettle();
    expect(_table(tester), same(RetroColors.light));
    final lit = find.byWidgetPredicate((w) => w is RetroChipButton && w.accent);
    expect(lit, findsNWidgets(4), reason: 'Draw, Deck, Sound and Day');
    await tester.tap(chip('Look: day'));
    await tester.pumpAndSettle();
    expect(lit, findsNWidgets(3), reason: 'Auto lights neither Look tile');
  });
}
