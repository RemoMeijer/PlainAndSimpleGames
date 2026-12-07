import 'package:plainsimplegames_core/games/mines/rules.dart';

import 'dart:ui';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plainsimplegames/games/mines/cover.dart';
import 'package:plainsimplegames/games/sudoku/cover.dart';
import 'package:plainsimplegames/l10n/app_localizations.dart';
import 'package:plainsimplegames/retro/colors.dart';
import 'package:plainsimplegames/retro/cover_art.dart';

void main() {
  for (final (name, colors) in [
    ('light', RetroColors.light),
    ('night', RetroColors.night),
  ]) {
    testWidgets('Minesweeper\'s and Sudoku\'s covers paint in $name', (
      tester,
    ) async {
      late CoverArt mines;
      late CoverArt sudoku;
      await tester.pumpWidget(
        MediaQuery(
          data: MediaQueryData(platformBrightness: colors.brightness),
          child: Localizations(
            locale: const Locale('en'),
            delegates: AppLocalizations.localizationsDelegates,
            child: Builder(
              builder: (context) {
                mines = minesCover(context, const MinesRules().defaultOptions);
                sudoku = sudokuCover(context);
                return const SizedBox();
              },
            ),
          ),
        ),
      );
      expect(mines.face, colors.msCover);
      expect(sudoku.face, colors.sdCover);
      for (final art in [mines, sudoku]) {
        art.drawing(
          Canvas(PictureRecorder()),
          const Rect.fromLTWH(0, 0, 196, 196),
        );
      }
    });
  }
}
