import 'package:flutter/widgets.dart';
import 'package:plainsimplegames_core/games/sudoku/state.dart';

import '../../l10n/app_localizations.dart';
import '../../retro/colors.dart';
import 'board_painter.dart';
import 'layout.dart';

/// The Sudoku board (docs/games/sudoku.md §10): one painter, one gesture detector, a tap mapped
/// to its cell by arithmetic and handed to [onCellTap]. It is as big as the square that fits
/// its constraints.
class SudokuBoard extends StatelessWidget {
  const SudokuBoard({
    required this.state,
    required this.onCellTap,
    this.selected,
    this.number = 0,
    this.shakeCell,
    this.shake,
    this.lift,
    super.key,
  });

  final SudokuState state;
  final void Function(int cell) onCellTap;

  /// See [SudokuBoardPainter].
  final int? selected;
  final int number;
  final int? shakeCell;
  final Animation<double>? shake;
  final Animation<double>? lift;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final geometry = SudokuBoardGeometry(constraints.biggest.shortestSide);
      return GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapUp: (details) {
          if (geometry.cellAt(details.localPosition) case final cell?) {
            onCellTap(cell);
          }
        },
        // Its own layer, so a pressed chip or the rising win card don't repaint the cells.
        child: RepaintBoundary(
          child: CustomPaint(
            size: Size.square(geometry.size),
            painter: SudokuBoardPainter(
              state: state,
              geometry: geometry,
              colors: RetroColors.of(context),
              l10n: AppLocalizations.of(context),
              textDirection: Directionality.of(context),
              onTap: onCellTap,
              selected: selected,
              number: number,
              shakeCell: shakeCell,
              shake: shake,
              lift: lift,
            ),
          ),
        ),
      );
    },
  );
}
