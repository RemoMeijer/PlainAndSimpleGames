import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:plainsimplegames/games/sudoku/board.dart';
import 'package:plainsimplegames/games/sudoku/board_painter.dart';
import 'package:plainsimplegames/games/sudoku/layout.dart';
import 'package:plainsimplegames/games/sudoku/screen.dart';
import 'package:plainsimplegames/l10n/app_localizations.dart';
import 'package:plainsimplegames/platform/storage.dart';
import 'package:plainsimplegames/retro/chip_button.dart';
import 'package:plainsimplegames/session/session_controller.dart';
import 'package:plainsimplegames/session/settings.dart';
import 'package:plainsimplegames/session/sound_effects.dart';
import 'package:plainsimplegames_core/games/sudoku/exact_solver.dart';
import 'package:plainsimplegames_core/games/sudoku/move.dart';
import 'package:plainsimplegames_core/games/sudoku/rules.dart';

import '../../platform/fake_sound.dart';

/// The Sudoku screen on a fixed deal (seed 0, then 1, 2, …), as the tests drive it.
final class SudokuHarness {
  SudokuHarness._(this.game, this.settings, this.sound, this.storage);

  final SudokuController game;
  final SettingsController settings;
  final FakeSound sound;
  final AppStorage storage;

  /// The solution of the game on the table.
  List<int> get solution {
    final state = game.state;
    return solveExact([
      for (var c = 0; c < 81; c++) state.isGiven(c) ? state.cells[c] : 0,
    ]).solution!;
  }

  /// The first empty cell, and the ones after it.
  List<int> get empty => [
    for (var c = 0; c < 81; c++)
      if (game.state.cells[c] == 0) c,
  ];

  /// The first given cell.
  int get given => game.state.given.indexWhere((g) => g != 0);

  /// Writes the solution in every cell of the player's but [left], as one group.
  void fillBut(int left) {
    final s = solution;
    final state = game.state;
    game.play([
      for (var c = 0; c < 81; c++)
        if (c != left && !state.isGiven(c) && state.cells[c] != s[c])
          SudokuMove.put(c, s[c]),
    ]);
  }
}

Finder chip(String label) => find.byWidgetPredicate(
  (w) => w is RetroChipButton && w.semanticLabel == label,
);

Finder key(int key) => find.byKey(ValueKey('sudoku-key-$key'));

Future<SudokuHarness> pumpSudoku(
  WidgetTester tester, {
  Size screen = const Size(390, 844),
  EdgeInsets padding = EdgeInsets.zero,
  double textScale = 1,
  bool reducedMotion = false,
  Brightness brightness = Brightness.light,
  void Function(SettingsController settings)? before,
}) async {
  tester.view
    ..physicalSize = screen
    ..devicePixelRatio = 1
    ..padding = FakeViewPadding(
      left: padding.left,
      top: padding.top,
      right: padding.right,
      bottom: padding.bottom,
    );
  tester.platformDispatcher.platformBrightnessTestValue = brightness;
  addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
  addTearDown(tester.view.reset);
  final storage = AppStorage(Directory.systemTemp.createTempSync('sudoku'));
  addTearDown(() => storage.directory.deleteSync(recursive: true));
  final settings = (await tester.runAsync(
    () => SettingsController.load(storage),
  ))!;
  before?.call(settings);
  const rules = SudokuRules();
  final controller = SessionController(
    rules,
    newSeed: (options, previous) => previous == null ? 0 : previous + 1,
    newOptions: () => settings.optionsFor(rules),
  );
  addTearDown(controller.dispose);
  final sound = FakeSound();
  await tester.pumpWidget(
    MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(
          textScaler: TextScaler.linear(textScale),
          disableAnimations: reducedMotion,
        ),
        child: child!,
      ),
      home: SudokuScreen(controller, settings, SoundEffects(settings, sound)),
    ),
  );
  return SudokuHarness._(controller, settings, sound, storage);
}

/// Where cell [c] of the board on screen lies.
Offset cellCentre(WidgetTester tester, int c) {
  final board = tester.getRect(find.byType(SudokuBoard));
  return board.topLeft +
      SudokuBoardGeometry(board.shortestSide).cellRect(c).center;
}

Future<void> tapCell(WidgetTester tester, int c) async {
  await tester.tapAt(cellCentre(tester, c));
  await tester.pump();
}

Future<void> tapKey(WidgetTester tester, int k) async {
  await tester.tap(key(k));
  await tester.pump();
}

/// The board's painter as it paints now.
SudokuBoardPainter boardPainter(WidgetTester tester) =>
    tester
            .widget<CustomPaint>(
              find.descendant(
                of: find.byType(SudokuBoard),
                matching: find.byType(CustomPaint),
              ),
            )
            .painter!
        as SudokuBoardPainter;
