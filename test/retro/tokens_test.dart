import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:plainsimplegames/app.dart';
import 'package:plainsimplegames/platform/storage.dart';
import 'package:plainsimplegames/session/settings.dart';
import 'package:plainsimplegames/session/sound_effects.dart';
import 'package:plainsimplegames/session/stats.dart';
import 'package:plainsimplegames/retro/colors.dart';
import 'package:plainsimplegames/retro/shape.dart';
import 'package:plainsimplegames/retro/theme.dart';
import 'package:plainsimplegames/retro/type.dart';

import '../platform/fake_sound.dart';

void main() {
  test('light and night tokens hold the look sheet values (look.md §3.2)', () {
    const light = RetroColors.light;
    const night = RetroColors.night;
    expect(light.bg, const Color(0xFFF5EDE5));
    expect(night.bg, const Color(0xFF12151C));
    expect(light.chromeSoft, const Color(0xFF705E58));
    expect(light.hudSoft, const Color(0xFF705E58));
    expect(light.accent, const Color(0xFF2D6A66));
    expect(night.accent, const Color(0xFF7CC8BD));
    expect(night.onAccent, const Color(0xFF0F2421));
    expect(light.table, const Color(0xFFEEDDD3));
    expect(night.table, const Color(0xFF181F28));
    expect(light.red, const Color(0xFFBC3240));
    expect(night.paper, const Color(0xFFEAE3D6));
    expect(night.back, const Color(0xFF22504C));
    expect(light.msLine, const Color(0xFF7F9DBC));
    expect(night.msLine, const Color(0xFF5D7DA3));
    expect(light.msHollow, const Color(0xFFDCD5CA));
    expect(night.msTile, const Color(0xFF48423A));
    expect(light.msGridLine, const Color.fromRGBO(46, 43, 39, .16));
    expect(night.msFlag, const Color(0xFFFF7A70));
    expect(light.msNumbers, hasLength(8));
    expect(light.msNumbers.first, const Color(0xFF2459B5));
    expect(night.msNumbers.last, const Color(0xFFADA69C));
    expect(light.shadow, const Color.fromRGBO(112, 72, 56, .16));
    expect(night.glow, const Color.fromRGBO(243, 182, 174, .18));
    expect(light.glow.a, 0);
    expect(light.mark, light.solCircle);
    expect(night.mark, night.solCircle);
  });

  test('shape and type tokens follow look.md §2.1 and §5', () {
    expect(48 * RetroShape.radiusCardOfWidth, 6);
    expect(RetroShape.radiusChip, 12);
    expect(RetroShape.radiusLid, 18);
    expect(RetroType.fontFamily, 'Nunito');
    expect(RetroType.wordmark.letterSpacing, closeTo(4.08, 1e-9));
    expect(RetroType.chipLabel.fontWeight, const FontWeight(750));
    expect(RetroType.moveCount.fontFeatures, [
      const FontFeature.tabularFigures(),
    ]);
    final rank = RetroType.cardRank(48);
    expect(rank.fontSize, 16);
    expect(rank.letterSpacing, closeTo(-0.64, 1e-9));
  });

  test('the Material theme takes its colours from the tokens', () {
    for (final colors in [RetroColors.light, RetroColors.night]) {
      final theme = retroTheme(colors);
      expect(theme.brightness, colors.brightness);
      expect(theme.colorScheme.primary, colors.accent);
      expect(theme.colorScheme.surface, colors.chip);
      expect(theme.colorScheme.onSurface, colors.chipInk);
      expect(theme.scaffoldBackgroundColor, colors.bg);
    }
    expect(retroTheme(RetroColors.light).brightness, Brightness.light);
    expect(retroTheme(RetroColors.night).brightness, Brightness.dark);
  });

  for (final (platform, expected) in [
    (Brightness.light, RetroColors.light),
    (Brightness.dark, RetroColors.night),
  ]) {
    testWidgets('a $platform system picks the matching tokens', (tester) async {
      late RetroColors picked;
      await tester.pumpWidget(
        MediaQuery(
          data: MediaQueryData(platformBrightness: platform),
          child: Builder(
            builder: (context) {
              picked = RetroColors.of(context);
              return const SizedBox();
            },
          ),
        ),
      );
      expect(picked, same(expected));
    });
  }

  testWidgets('the app uses the token theme in light and dark', (tester) async {
    final storage = AppStorage(Directory.systemTemp.createTempSync('retro'));
    addTearDown(() => storage.directory.deleteSync(recursive: true));

    final settings = await tester.runAsync(
      () => SettingsController.load(storage),
    );
    final stats = await tester.runAsync(() => StatsController.load(storage));
    await tester.pumpWidget(
      PlainSimpleGamesApp(
        storage: storage,
        settings: settings!,
        stats: stats!,
        sound: SoundEffects(settings, FakeSound()),
      ),
    );
    final app = tester.widget<MaterialApp>(find.byType(MaterialApp));
    expect(app.theme!.colorScheme.primary, RetroColors.light.accent);
    expect(app.theme!.scaffoldBackgroundColor, RetroColors.light.bg);
    expect(app.darkTheme!.colorScheme.primary, RetroColors.night.accent);
    expect(app.darkTheme!.brightness, Brightness.dark);
  });
}
