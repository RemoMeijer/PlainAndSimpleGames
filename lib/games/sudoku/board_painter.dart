import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/animation.dart';
import 'package:flutter/rendering.dart';
import 'package:plainsimplegames_core/games/sudoku/grid.dart';
import 'package:plainsimplegames_core/games/sudoku/state.dart';

import '../../l10n/app_localizations.dart';
import '../../retro/colors.dart';
import '../../retro/grain.dart';
import '../../retro/surface.dart';
import '../../retro/type.dart';
import 'layout.dart';

/// The screen-reader label of [state]'s cell [c] (docs/games/sudoku.md §10): "Row 3, column 5:
/// 7, given", "Row 1, column 2: empty, notes 1, 4, 7", "…: 3, clashes".
String sudokuCellLabel(AppLocalizations l10n, SudokuState state, int c) {
  final number = state.cells[c];
  final String content;
  if (number == 0) {
    final notes = [
      for (var n = 1; n <= 9; n++)
        if (state.hasNote(c, n)) n,
    ];
    content = notes.isEmpty
        ? l10n.sudokuCellEmpty
        : l10n.sudokuCellNotes(notes.join(', '));
  } else {
    final shown = state.isGiven(c)
        ? l10n.sudokuCellGiven(number)
        : l10n.sudokuCellPlaced(number);
    content = clashes(state.cells, c) ? l10n.sudokuCellClashes(shown) : shown;
  }
  return l10n.sudokuCell(rowOf(c) + 1, columnOf(c) + 1, content);
}

/// How far a box of the board is lifted [t] of the way through the win's box-by-box lift
/// (look.md §13.3): box [b] starts 70 ms after the one before, rises about 7 pt (at the
/// reference board, scaled by [scale]) and settles, 420 ms each, about 1 s in all.
double boxLift(int b, double t, double scale) {
  final ms = t * liftDuration.inMilliseconds - b * _liftStagger;
  final local = (ms / _liftEach).clamp(0.0, 1.0);
  final up = local < .4
      ? Curves.easeOut.transform(local / .4)
      : 1 - Curves.easeIn.transform((local - .4) / .6);
  return 7 * scale * up;
}

const _liftStagger = 70;
const _liftEach = 420;

/// The whole lift: the last box starts 8 × 70 ms in and takes 420 ms.
const liftDuration = Duration(milliseconds: 8 * _liftStagger + _liftEach);

/// The sideways offset of the small shake [t] of the way through (look.md §10.5): 0 → −3 → 3 →
/// −1.5 → 0 pt.
double shakeOffset(double t) {
  const keys = [0.0, -3.0, 3.0, -1.5, 0.0];
  final at = Curves.easeOut.transform(t.clamp(0.0, 1.0)) * (keys.length - 1);
  final i = math.min(at.floor(), keys.length - 2);
  return keys[i] + (keys[i + 1] - keys[i]) * (at - i);
}

/// The 160 ms shake of look.md §10.5 is 170 ms long.
const shakeDuration = Duration(milliseconds: 170);

/// The whole Sudoku board in one painter (docs/games/sudoku.md §10, look.md §13.3): the card
/// with its edge strip and shadow, the selection's sky tints under the lines, cell and box
/// lines, numbers, pencil marks and clash marks. Each cell is one semantics node with a tap.
///
/// It repaints when the state, the highlights or the colours change, and while [lift] or
/// [shake] runs; both are stopped at rest, so nothing ticks while the board is idle.
class SudokuBoardPainter extends CustomPainter {
  SudokuBoardPainter({
    required this.state,
    required this.geometry,
    required this.colors,
    required this.l10n,
    required this.textDirection,
    required this.onTap,
    this.selected,
    this.number = 0,
    this.shakeCell,
    this.shake,
    this.lift,
  }) : super(repaint: Listenable.merge([RetroGrain.tile, ?shake, ?lift]));

  final SudokuState state;
  final SudokuBoardGeometry geometry;
  final RetroColors colors;
  final AppLocalizations l10n;
  final TextDirection textDirection;

  /// Called with a cell a screen reader activates.
  final void Function(int cell) onTap;

  /// The selected cell (Cell first), tinted with its row, column and box.
  final int? selected;

  /// The highlighted number, 1–9, or 0 for none: its cells and its pencil marks are tinted.
  final int number;

  /// The cell [shake] shakes, if any.
  final int? shakeCell;
  final Animation<double>? shake;

  /// The win's box-by-box lift, 0 → 1 over [liftDuration]; null or at rest lifts nothing.
  final Animation<double>? lift;

  @override
  void paint(Canvas canvas, Size size) {
    final g = geometry;
    final cell = g.cell;
    if (cell <= 0) return;
    _sizeTo(cell);
    _surface(colors, g.edge).paint(
      canvas,
      RRect.fromRectAndRadius(
        Offset.zero & Size.square(g.size),
        Radius.circular(g.radius),
      ),
    );
    final seen = selected == null ? const <int>{} : {...peers[selected!]};
    final lifting = lift?.value ?? 0;
    final scale = g.size / 358;
    for (var b = 0; b < 9; b++) {
      final up = lifting > 0 && lifting < 1 ? boxLift(b, lifting, scale) : 0.0;
      canvas
        ..save()
        ..translate(0, -up);
      _box(canvas, b, seen);
      canvas.restore();
    }
    // Box lines across the whole grid, round ends, over everything.
    _line
      ..color = colors.sdBoxLine
      ..strokeWidth = g.boxLine;
    final grid = g.grid;
    for (var i = 1; i < 3; i++) {
      final x = grid.left + i * 3 * cell, y = grid.top + i * 3 * cell;
      canvas
        ..drawLine(Offset(x, grid.top), Offset(x, grid.bottom), _line)
        ..drawLine(Offset(grid.left, y), Offset(grid.right, y), _line);
    }
  }

  /// Box [b]'s tints, its thin lines and the content of its nine cells.
  void _box(Canvas canvas, int b, Set<int> seen) {
    final g = geometry;
    final cells = [
      for (var c = 0; c < cellCount; c++)
        if (boxOf(c) == b) c,
    ];
    for (final c in cells) {
      final tint = c == selected
          ? colors.sdSelect
          : number != 0 && state.cells[c] == number
          ? colors.sdSame
          : seen.contains(c)
          ? colors.sdPeer
          : null;
      if (tint != null) canvas.drawRect(g.cellRect(c), _fill..color = tint);
    }
    final box = g.boxRect(b);
    _thin
      ..color = colors.sdCellLine
      ..strokeWidth = g.cellLine;
    for (var i = 1; i < 3; i++) {
      final x = box.left + i * g.cell, y = box.top + i * g.cell;
      canvas
        ..drawLine(Offset(x, box.top), Offset(x, box.bottom), _thin)
        ..drawLine(Offset(box.left, y), Offset(box.right, y), _thin);
    }
    for (final c in cells) {
      final dx = c == shakeCell && shake != null
          ? shakeOffset(shake!.value) * g.size / 358
          : 0.0;
      _cell(canvas, g.cellRect(c).shift(Offset(dx, 0)), c);
    }
  }

  void _cell(Canvas canvas, Rect rect, int c) {
    final n = state.cells[c];
    final size = rect.width;
    if (n != 0) {
      final clash = clashes(state.cells, c);
      final given = state.isGiven(c);
      final color = clash
          ? colors.sdClash
          : given
          ? colors.sdGiven
          : colors.sdPlayer;
      final text = _text(
        n,
        color,
        given ? FontWeight.w800 : FontWeight.w700,
        size * .6,
      );
      text.paint(canvas, rect.center - Offset(text.width / 2, text.height / 2));
      if (clash) {
        // A shape as well as a colour (look.md §14): the small corner, top right.
        final side = size * .3;
        canvas.drawPath(
          Path()
            ..moveTo(rect.right - side, rect.top)
            ..lineTo(rect.right, rect.top)
            ..lineTo(rect.right, rect.top + side)
            ..close(),
          _fill..color = colors.sdClash,
        );
      }
      return;
    }
    final notes = state.notes[c];
    if (notes == 0) return;
    for (var m = 1; m <= 9; m++) {
      if (notes >> (m - 1) & 1 == 0) continue;
      final centre =
          rect.topLeft +
          Offset(
            size * (.2 + .3 * ((m - 1) % 3)),
            size * (.2 + .3 * ((m - 1) ~/ 3)),
          );
      final chosen = m == number;
      if (chosen) {
        canvas.drawCircle(centre, size * .13, _fill..color = colors.sdSame);
      }
      final text = _text(
        m,
        chosen ? colors.sdGiven : colors.sdNote,
        chosen ? FontWeight.w800 : FontWeight.w600,
        size * .22,
      );
      text.paint(canvas, centre - Offset(text.width / 2, text.height / 2));
    }
  }

  /// [n] in [color] and [weight] at [fontSize], laid out once per board size
  /// (docs/ARCHITECTURE.md §9): the nine numbers and marks in a few inks.
  static TextPainter _text(
    int n,
    Color color,
    FontWeight weight,
    double fontSize,
  ) => _texts[(n, color, weight, fontSize)] ??= TextPainter(
    text: TextSpan(
      // A digit is the same in every language we ship; it is not UI text.
      text: n.toString(),
      style: TextStyle(
        fontFamily: RetroType.fontFamily,
        fontSize: fontSize,
        fontWeight: weight,
        color: color,
        height: 1,
        leadingDistribution: TextLeadingDistribution.even,
      ),
    ),
    textDirection: TextDirection.ltr,
    // Sized from the cell, not the system text scale (sheet §10).
    textScaler: TextScaler.noScaling,
    maxLines: 1,
  )..layout();

  /// Drops the laid-out text of another board size: one board size paints at a time.
  static void _sizeTo(double cell) {
    if (cell == _textCell) return;
    for (final painter in _texts.values) {
      painter.dispose();
    }
    _texts.clear();
    _textCell = cell;
  }

  static final _texts = <(int, Color, FontWeight, double), TextPainter>{};
  static double _textCell = 0;

  static SurfacePaints _surface(RetroColors colors, double edge) =>
      _surfaces[(colors, edge)] ??= SurfacePaints(
        face: colors.sdBoard,
        edge: colors.sdBoardEdge,
        edgeHeight: edge,
        // A card's resting shadow, `1 3 5 shadow` (look.md §4.2).
        resting: [
          BoxShadow(
            color: colors.shadow,
            offset: const Offset(1, 3),
            blurRadius: 5,
          ),
        ],
      );

  static final _surfaces = <(RetroColors, double), SurfacePaints>{};

  @override
  SemanticsBuilderCallback get semanticsBuilder =>
      (size) => [
        for (var c = 0; c < cellCount; c++)
          CustomPainterSemantics(
            rect: geometry.cellRect(c),
            properties: SemanticsProperties(
              label: sudokuCellLabel(l10n, state, c),
              selected: c == selected,
              textDirection: textDirection,
              onTap: () => onTap(c),
            ),
          ),
      ];

  @override
  bool shouldRepaint(SudokuBoardPainter old) =>
      !identical(old.state, state) ||
      old.geometry != geometry ||
      !identical(old.colors, colors) ||
      old.selected != selected ||
      old.number != number ||
      old.shakeCell != shakeCell ||
      old.shake != shake ||
      old.lift != lift;

  @override
  bool shouldRebuildSemantics(SudokuBoardPainter oldDelegate) =>
      !identical(oldDelegate.state, state) ||
      oldDelegate.geometry != geometry ||
      oldDelegate.selected != selected ||
      !identical(oldDelegate.l10n, l10n) ||
      oldDelegate.textDirection != textDirection;
}

// Painting is single-threaded, so these serve every cell (docs/ARCHITECTURE.md §9: reuse Paint).
final _fill = Paint();
final _thin = Paint();
final _line = Paint()..strokeCap = StrokeCap.round;
