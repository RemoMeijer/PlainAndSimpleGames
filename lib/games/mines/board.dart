import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:plainsimplegames_core/games/mines/move.dart';
import 'package:plainsimplegames_core/games/mines/state.dart';

import '../../l10n/app_localizations.dart';
import '../../retro/colors.dart';
import '../../retro/shape.dart';
import 'board_painter.dart';
import 'input.dart';
import 'layout.dart';

/// The Minesweeper board (docs/games/mines.md §7, §10; look.md §13.2): fitted to the space it
/// gets in the orientation with the biggest cells, pinch-zoomable until a cell is about 44 dp.
/// A tap or long-press on a cell, or a screen reader's tap or long-press action, plays the move
/// of `input.dart` through [onMove], as a group of one; one that means nothing calls nothing.
class MinesBoard extends StatelessWidget {
  const MinesBoard({
    required this.state,
    this.onMove = _ignoreMove,
    this.flagMode = false,
    super.key,
  });

  final MinesState state;
  final void Function(List<MinesMove> group) onMove;

  /// The flag-mode chip is on: tap and long-press swap (docs/games/mines.md §7).
  final bool flagMode;

  static void _ignoreMove(List<MinesMove> group) {}

  void _tap(int cell) {
    final move = tapMove(state, cell, flagMode: flagMode);
    if (move != null) onMove([move]);
  }

  void _longPress(int cell) {
    final move = longPressMove(state, cell, flagMode: flagMode);
    if (move == null) return;
    unawaited(HapticFeedback.vibrate());
    onMove([move]);
  }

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
            // Single tap and long-press only: InteractiveViewer's pan and pinch win the gesture
            // arena once a finger moves past the slop, and then neither of these fires.
            onTapUp: (details) {
              final cell = layout.cellAt(details.localPosition);
              if (cell != null) _tap(cell);
            },
            onLongPressStart: (details) {
              final cell = layout.cellAt(details.localPosition);
              if (cell != null) _longPress(cell);
            },
            // Its own layer, so the clock ticking above, a pinch or the win card don't repaint the cells.
            child: RepaintBoundary(
              child: CustomPaint(
                size: layout.size,
                painter: MinesBoardPainter(
                  state: state,
                  layout: layout,
                  colors: RetroColors.of(context),
                  l10n: AppLocalizations.of(context),
                  textDirection: Directionality.of(context),
                  onTap: _tap,
                  onLongPress: _longPress,
                  flagMode: flagMode,
                ),
              ),
            ),
          ),
        ),
      );
    },
  );
}
