// Store screenshots, rendered by the app itself: no status bar, navigation bar or notifications.
//
//   tool/screenshots.sh
//
// Not part of tool/check.sh (it lives outside test/). Each shot boots the real app on a fresh
// storage folder holding the save and stats files of the position to show, at one of Play's
// device sizes with no system insets, and writes the PNG into fastlane's image folders. The
// positions are core's frozen golden saves, so every run draws the same pictures.
//
// The host draws with Skia, a phone with Impeller: shadows and blur can differ a little, so look
// at the result before committing it.
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:plainsimplegames/main.dart';
import 'package:plainsimplegames/platform/storage.dart';
import 'package:plainsimplegames/shell/play_button.dart';

const _images = 'fastlane/metadata/android/en-US/images';

/// Play's device types: pixels, pixels per dp, folder. A 9:16 phone at a common width (411 dp;
/// Play wants at most 2:1), and tablets at the widths Android calls 7" (600 dp) and 10" (800 dp).
/// The 7" stands upright, the 10" lies sideways, the way most people hold one: Play shows the
/// tablet shots to people browsing on a tablet or Chromebook, so both ways get seen.
const _devices = [
  (size: Size(1080, 1920), ratio: 2.625, folder: 'phoneScreenshots'),
  (size: Size(1200, 1920), ratio: 2.0, folder: 'sevenInchScreenshots'),
  (size: Size(2560, 1600), ratio: 2.0, folder: 'tenInchScreenshots'),
];

/// What the Statistics shot shows: a player who has been at it for a while.
const _stats =
    '{"klondike":{"draw1":{"played":48,"won":31,"bestMs":152000},'
    '"draw3":{"played":9,"won":4,"bestMs":291000}}}';

/// One screenshot: the files the app finds, day or night, and how to get from home to the
/// screen to show.
typedef _Shot = ({
  String name,
  Map<String, String> files,
  bool night,
  Future<void> Function(WidgetTester tester)? drive,
});

/// The frozen mid-game save of [game] (core's golden files), where the app keeps its save.
Map<String, String> _save(String game, String file) => {
  'saves/$game.json': File('core/test/golden/$game/$file').readAsStringSync(),
};

/// In store order: Play shows the first ones most.
final List<_Shot> _shots = [
  (
    name: 'solitaire',
    files: _save('klondike', 'draw1_mid_game_save.json'),
    night: false,
    drive: (tester) => _play(tester, 0),
  ),
  (
    name: 'minesweeper',
    files: _save('mines', 'mid_game_save.json'),
    night: false,
    drive: (tester) => _play(tester, 1),
  ),
  (
    name: 'sudoku',
    files: _save('sudoku', 'mid_game_save.json'),
    night: false,
    drive: (tester) => _play(tester, 2),
  ),
  (name: 'home', files: const {}, night: false, drive: null),
  (
    name: 'solitaire at night',
    files: _save('klondike', 'draw1_mid_game_save.json'),
    night: true,
    drive: (tester) => _play(tester, 0),
  ),
  (
    name: 'sudoku at night',
    files: _save('sudoku', 'mid_game_save.json'),
    night: true,
    drive: (tester) => _play(tester, 2),
  ),
  (
    name: 'statistics',
    files: {
      ..._save('klondike', 'draw1_mid_game_save.json'),
      'stats.json': _stats,
    },
    night: false,
    drive: (tester) async {
      await _play(tester, 0);
      await _settle(tester);
      await tester.tap(find.bySemanticsLabel('Statistics'));
    },
  ),
];

Future<void> _loadFont(String family, String path) async {
  final bytes = File(path).readAsBytesSync();
  await (FontLoader(
    family,
  )..addFont(Future.value(ByteData.sublistView(bytes)))).load();
}

void main() {
  setUpAll(() async {
    WidgetsApp.debugAllowBannerOverride = false; // no DEBUG ribbon
    await _loadFont('Nunito', 'assets/fonts/Nunito-Latin.ttf');
    // FLUTTER_ROOT is set by `flutter test`.
    final flutter = Platform.environment['FLUTTER_ROOT']!;
    await _loadFont(
      'MaterialIcons',
      '$flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
    );
    // Old shots go, so a shorter list leaves no stale ones behind.
    for (final device in _devices) {
      final folder = Directory('$_images/${device.folder}');
      if (folder.existsSync()) folder.deleteSync(recursive: true);
    }
  });

  for (final device in _devices) {
    for (final (index, shot) in _shots.indexed) {
      testWidgets('${device.folder} ${index + 1} ${shot.name}', (tester) async {
        tester.view
          ..physicalSize = device.size
          ..devicePixelRatio = device.ratio
          ..padding = FakeViewPadding.zero;
        tester.platformDispatcher.platformBrightnessTestValue = shot.night
            ? Brightness.dark
            : Brightness.light;
        addTearDown(tester.view.reset);
        addTearDown(tester.platformDispatcher.clearAllTestValues);

        final dir = Directory.systemTemp.createTempSync('store_shot');
        addTearDown(() => dir.deleteSync(recursive: true));
        shot.files.forEach((name, text) {
          File('${dir.path}/$name')
            ..createSync(recursive: true)
            ..writeAsStringSync(text);
        });

        final app = await tester.runAsync(
          () => buildApp(open: () async => AppStorage(dir)),
        );
        final boundary = GlobalKey();
        await tester.pumpWidget(RepaintBoundary(key: boundary, child: app));
        await _settle(tester);
        if (shot.drive case final drive?) {
          await drive(tester);
          await _settle(tester);
        }

        final render =
            boundary.currentContext!.findRenderObject()!
                as RenderRepaintBoundary;
        final png = await tester.runAsync(() async {
          final image = await render.toImage(pixelRatio: device.ratio);
          final data = await image.toByteData(format: ui.ImageByteFormat.png);
          image.dispose();
          return data!.buffer.asUint8List();
        });
        File('$_images/${device.folder}/${index + 1}.png')
          ..createSync(recursive: true)
          ..writeAsBytesSync(png!);
      });
    }
  }
}

/// Turns the home pager to game [page] (0 = the first) and presses Play.
Future<void> _play(WidgetTester tester, int page) async {
  for (var i = 0; i < page; i++) {
    await tester.fling(find.byType(PageView), const Offset(-300, 0), 1000);
    await _settle(tester);
  }
  await tester.tap(find.byType(PlayButton));
}

/// Lets file I/O and image decoding finish (they run on the real event loop), then lets every
/// animation end.
Future<void> _settle(WidgetTester tester) async {
  for (var pass = 0; pass < 20; pass++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 20)),
    );
    await tester.pump(const Duration(milliseconds: 100));
  }
  await tester.pumpAndSettle();
}
