import 'package:flutter/widgets.dart';
import 'package:plainsimplegames_core/games/mines/state.dart';

import '../../l10n/app_localizations.dart';
import '../../retro/colors.dart';
import '../../retro/shape.dart';
import 'board_painter.dart';
import 'layout.dart';

/// The Minesweeper board (docs/games/mines.md §7, §10; look.md §13.2): fitted to the space it
/// gets in the orientation with the biggest cells, pinch-zoomable until a cell is about 44 dp.
/// A tap on a cell, or a screen reader's tap action, calls [onTap] with the cell's core index.
class MinesBoard extends StatelessWidget {
  const MinesBoard({required this.state, this.onTap = _ignore, super.key});

  final MinesState state;
  final void Function(int cell) onTap;

  static void _ignore(int cell) {}

  /// Room around the board for its shadow (look.md §4.2: `1 3 5`).
  static const margin = 2 * RetroShape.spacing;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final layout = MinesLayout.fit(
        state.width,
        state.height,
        const EdgeInsets.all(margin).deflateSize(constraints.biggest),
      );
      return InteractiveViewer(
        maxScale: layout.maxScale,
        child: Center(
          child: GestureDetector(
            onTapUp: (details) {
              final cell = layout.cellAt(details.localPosition);
              if (cell != null) onTap(cell);
            },
            child: CustomPaint(
              size: layout.size,
              painter: MinesBoardPainter(
                state: state,
                layout: layout,
                colors: RetroColors.of(context),
                l10n: AppLocalizations.of(context),
                textDirection: Directionality.of(context),
                onTap: onTap,
              ),
            ),
          ),
        ),
      );
    },
  );
}
