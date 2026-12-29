import 'dart:async';

import 'package:flutter/gestures.dart';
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

  /// How long a press must last to place a flag: Flutter's 500 ms default made flagging slow, and
  /// a press let go just short of it opened the cell instead (PO, 2026-12-07).
  static const flagHold = Duration(milliseconds: 300);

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
      return _CountFingers(
        builder: (fingers) => InteractiveViewer(
          // A zoom and pan belong to one board size in one viewport: kept across another, they
          // show a small board huge or leave it outside. Moves and new games of the same size
          // keep them.
          key: ValueKey((state.width, state.height, constraints.biggest)),
          maxScale: layout.maxScale,
          child: Center(
            child: RawGestureDetector(
              // Single tap and long-press only: InteractiveViewer's pan and pinch win the gesture
              // arena once a finger moves past the slop, and then neither of these fires.
              gestures: {
                TapGestureRecognizer:
                    GestureRecognizerFactoryWithHandlers<TapGestureRecognizer>(
                      TapGestureRecognizer.new,
                      (t) => t.onTapUp = (details) {
                        final cell = layout.cellAt(details.localPosition);
                        if (cell != null) _tap(cell);
                      },
                    ),
                LongPressGestureRecognizer:
                    GestureRecognizerFactoryWithHandlers<
                      LongPressGestureRecognizer
                    >(
                      () => LongPressGestureRecognizer(duration: flagHold),
                      (l) => l.onLongPressStart = (details) {
                        final cell = layout.cellAt(details.localPosition);
                        // A finger held still while another starts a pinch is no flag.
                        if (cell != null && fingers.down < 2) _longPress(cell);
                      },
                    ),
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
        ),
      );
    },
  );
}

/// How many fingers are on the board right now.
final class _Fingers {
  int down = 0;
}

/// Counts the fingers on its child, kept across rebuilds (the clock rebuilds the board each second).
class _CountFingers extends StatefulWidget {
  const _CountFingers({required this.builder});

  final Widget Function(_Fingers fingers) builder;

  @override
  State<_CountFingers> createState() => _CountFingersState();
}

class _CountFingersState extends State<_CountFingers> {
  final _fingers = _Fingers();

  @override
  Widget build(BuildContext context) => Listener(
    onPointerDown: (_) => _fingers.down++,
    onPointerUp: (_) => _fingers.down--,
    onPointerCancel: (_) => _fingers.down--,
    child: widget.builder(_fingers),
  );
}
