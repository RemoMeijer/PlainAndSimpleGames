import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:plainsimplegames_core/engine/rules.dart';
import 'package:plainsimplegames_core/games/mines/grid.dart';
import 'package:plainsimplegames_core/games/mines/rules.dart';
import 'package:plainsimplegames_core/games/mines/state.dart';

import '../../l10n/app_localizations.dart';
import '../../retro/colors.dart';
import '../../retro/type.dart';
import 'input.dart';
import 'layout.dart';

/// What a cell shows (docs/games/mines.md §9, look.md §13.2). The names are also the keywords of
/// the `minesCellState` ARB message.
enum MinesCellLook {
  closed,
  flag,

  /// Open; the count says whether it shows a number.
  empty,

  /// A mine shown after a loss.
  mine,

  /// The mine that lost the game.
  exploded,

  /// A flag on a cell without a mine, shown after a loss.
  wrongFlag,
}

/// What [state]'s cell [index] shows. After a win the remaining mines show as flags: display
/// only, the state is not changed (sheet §9).
MinesCellLook minesCellLook(MinesState state, Outcome outcome, int index) {
  final byte = state.cells[index];
  final mine = byte & mineBit != 0;
  if (index == state.exploded) return MinesCellLook.exploded;
  if (byte & openBit != 0) return MinesCellLook.empty;
  if (byte & flagBit != 0) {
    return outcome == Outcome.lost && !mine
        ? MinesCellLook.wrongFlag
        : MinesCellLook.flag;
  }
  if (mine && outcome == Outcome.lost) return MinesCellLook.mine;
  if (mine && outcome == Outcome.won) return MinesCellLook.flag;
  return MinesCellLook.closed;
}

/// The screen-reader label of [state]'s cell [index], with the row and column as [layout] shows
/// them.
String minesCellLabel(
  AppLocalizations l10n,
  MinesState state,
  MinesLayout layout,
  Outcome outcome,
  int index,
) {
  final look = minesCellLook(state, outcome, index);
  final count = state.cells[index] & countMask;
  final (column, row) = layout.shownAt(index);
  return l10n.minesCell(
    row + 1,
    column + 1,
    look == MinesCellLook.empty && count > 0
        ? l10n.minesCellCount(count)
        : l10n.minesCellState(look.name),
  );
}

/// The whole board in one painter (docs/ARCHITECTURE.md §8, look.md §13.2): the frame with its
/// rounded outer corners and resting shadow, the sunken open field with its hairlines, the
/// bevelled closed tiles, numbers, flags and mines. Each cell is one semantics node.
class MinesBoardPainter extends CustomPainter {
  MinesBoardPainter({
    required this.state,
    required this.layout,
    required this.colors,
    required this.l10n,
    required this.textDirection,
    required this.onTap,
    this.onLongPress = _ignore,
    this.flagMode = false,
  });

  final MinesState state;
  final MinesLayout layout;
  final RetroColors colors;
  final AppLocalizations l10n;

  /// The labels' reading direction.
  final TextDirection textDirection;

  /// Called with the core index of a cell a screen reader activates.
  final void Function(int cell) onTap;

  /// Called with the core index of a cell a screen reader long-presses; offered only on cells
  /// where a long-press plays a move with [flagMode].
  final void Function(int cell) onLongPress;
  final bool flagMode;

  static void _ignore(int cell) {}

  static const _rules = MinesRules();

  @override
  void paint(Canvas canvas, Size size) {
    final l = layout;
    if (l.cell <= 0) return;
    final outer = RRect.fromRectAndRadius(
      Offset.zero & l.size,
      Radius.circular(l.radius),
    );
    // The card's resting shadow, `1 3 5 shadow` (look.md §4.2): the board lies on the table.
    canvas
      ..drawRRect(outer.shift(const Offset(1, 3)), _shadow(colors))
      ..drawRRect(outer, _fill..color = colors.msFrame)
      ..drawRect(l.grid, _fill..color = colors.msHollow);

    final outcome = _rules.outcome(state);
    final unit = 1 / l.cell;
    final bevel = l.bevel * unit;
    final (light, dark) = _bevels(bevel);
    // Strokes 2 pt at 36 pt cells, never under 1 pt.
    final stroke = math.max(unit, 2 / 36);
    for (var i = 0; i < state.cells.length; i++) {
      final rect = l.cellRect(i);
      final look = minesCellLook(state, outcome, i);
      switch (look) {
        case MinesCellLook.closed ||
            MinesCellLook.flag ||
            MinesCellLook.wrongFlag:
          canvas.drawRect(rect, _fill..color = colors.msTile);
          _inCell(canvas, rect, () {
            canvas
              ..drawPath(light, _fill..color = colors.msBevelLight)
              ..drawPath(dark, _fill..color = colors.msBevelDark);
            if (look != MinesCellLook.closed) _flag(canvas, stroke);
            if (look == MinesCellLook.wrongFlag) _cross(canvas, stroke);
          });
        case MinesCellLook.empty ||
            MinesCellLook.mine ||
            MinesCellLook.exploded:
          if (look == MinesCellLook.exploded) {
            canvas.drawRect(rect, _fill..color = colors.msExploded);
          }
          _hairlines(canvas, rect);
          final count = state.cells[i] & countMask;
          if (look == MinesCellLook.empty && count > 0) {
            final text = _numeral(count, colors.msNumbers[count - 1], l.cell);
            text.paint(
              canvas,
              rect.center - Offset(text.width / 2, text.height / 2),
            );
          } else if (look != MinesCellLook.empty) {
            _inCell(
              canvas,
              rect,
              () => _mine(
                canvas,
                stroke,
                // The mine that went off is drawn in card paper (look.md §13.2).
                look == MinesCellLook.exploded
                    ? RetroColors.light.paper
                    : colors.msMine,
              ),
            );
          }
      }
    }
  }

  /// Runs [draw] with the canvas scaled so that [rect] is the unit square.
  static void _inCell(Canvas canvas, Rect rect, void Function() draw) {
    canvas
      ..save()
      ..translate(rect.left, rect.top)
      ..scale(rect.width);
    draw();
    canvas.restore();
  }

  /// The 1 pt `ms-grid-line` at the right and bottom of an open cell (look.md §13.2).
  void _hairlines(Canvas canvas, Rect rect) {
    _fill.color = colors.msGridLine;
    canvas
      ..drawRect(
        Rect.fromLTRB(rect.right - 1, rect.top, rect.right, rect.bottom),
        _fill,
      )
      ..drawRect(
        Rect.fromLTRB(rect.left, rect.bottom - 1, rect.right - 1, rect.bottom),
        _fill,
      );
  }

  /// The pennant: pole and foot in `ms-flag-pole`, cloth in `ms-flag`, in the unit square.
  void _flag(Canvas canvas, double stroke) {
    _line
      ..color = colors.msFlagPole
      ..strokeWidth = stroke;
    canvas
      ..drawLine(const Offset(.42, .2), const Offset(.42, .78), _line)
      ..drawLine(const Offset(.28, .78), const Offset(.64, .78), _line)
      ..drawPath(_cloth, _fill..color = colors.msFlag);
  }

  /// The cross over a wrong flag, in `ms-flag-pole`.
  void _cross(Canvas canvas, double stroke) {
    _line
      ..color = colors.msFlagPole
      ..strokeWidth = stroke;
    canvas
      ..drawLine(const Offset(.2, .2), const Offset(.8, .8), _line)
      ..drawLine(const Offset(.8, .2), const Offset(.2, .8), _line);
  }

  /// A solid ball with eight short spikes and a small highlight, in the unit square: a filled
  /// shape stays readable on small cells, where a thin ring fades (PO, 2026-12-07).
  static void _mine(Canvas canvas, double stroke, Color color) {
    _line
      ..color = color
      ..strokeWidth = stroke;
    _solid.color = color;
    const centre = Offset(.5, .5);
    for (var k = 0; k < 8; k++) {
      final d = Offset.fromDirection(k * math.pi / 4);
      canvas.drawLine(centre + d * .18, centre + d * .34, _line);
    }
    canvas.drawCircle(centre, .21, _solid);
    // The highlight: lighter on a dark ball, darker on a light one (the night mine, the one that
    // went off).
    _solid.color = color.computeLuminance() < .5
        ? Color.lerp(color, const Color(0xFFFFFFFF), .55)!
        : Color.lerp(color, const Color(0xFF000000), .3)!;
    canvas.drawCircle(const Offset(.43, .43), .055, _solid);
  }

  /// The light (top, left) and dark (bottom, right) bevel of a tile in the unit square, [b] wide,
  /// mitred at the corners. Kept for the last bevel width: one board size paints at a time.
  static (Path, Path) _bevels(double b) {
    if (b != _bevelWidth) {
      _bevelWidth = b;
      _bevelPaths = (
        Path()
          ..moveTo(0, 0)
          ..lineTo(1, 0)
          ..lineTo(1 - b, b)
          ..lineTo(b, b)
          ..lineTo(b, 1 - b)
          ..lineTo(0, 1)
          ..close(),
        Path()
          ..moveTo(1, 0)
          ..lineTo(1, 1)
          ..lineTo(0, 1)
          ..lineTo(b, 1 - b)
          ..lineTo(1 - b, 1 - b)
          ..lineTo(1 - b, b)
          ..close(),
      );
    }
    return _bevelPaths;
  }

  static double _bevelWidth = -1;
  static (Path, Path) _bevelPaths = (Path(), Path());

  /// The numeral [count] in [color], Nunito 800 at 0.58 × [cell], laid out once per count,
  /// colour and cell size; a new size drops the old ones (docs/ARCHITECTURE.md §9).
  static TextPainter _numeral(int count, Color color, double cell) {
    if (cell != _numeralCell) {
      for (final painter in _numerals.values) {
        painter.dispose();
      }
      _numerals.clear();
      _numeralCell = cell;
    }
    return _numerals[(count, color)] ??= TextPainter(
      text: TextSpan(
        // A digit is the same in every language we ship; it is not UI text.
        text: count.toString(),
        style: TextStyle(
          fontFamily: RetroType.fontFamily,
          fontSize: cell * 0.58,
          fontWeight: FontWeight.w800,
          color: color,
          height: 1,
          leadingDistribution: TextLeadingDistribution.even,
        ),
      ),
      textDirection: TextDirection.ltr,
      // Sized from the cell, not the system text scale (docs/ARCHITECTURE.md §8).
      textScaler: TextScaler.noScaling,
      maxLines: 1,
    )..layout();
  }

  static final _numerals = <(int, Color), TextPainter>{};
  static double _numeralCell = 0;

  static Paint _shadow(RetroColors colors) => _shadows[colors] ??= BoxShadow(
    color: colors.shadow,
    blurRadius: 5,
  ).toPaint();

  static final _shadows = <RetroColors, Paint>{};

  @override
  SemanticsBuilderCallback get semanticsBuilder => (size) {
    final outcome = _rules.outcome(state);
    return [
      for (var i = 0; i < state.cells.length; i++)
        CustomPainterSemantics(
          rect: layout.cellRect(i),
          properties: SemanticsProperties(
            label: minesCellLabel(l10n, state, layout, outcome, i),
            textDirection: textDirection,
            onTap: () => onTap(i),
            onLongPress: longPressMove(state, i, flagMode: flagMode) == null
                ? null
                : () => onLongPress(i),
          ),
        ),
    ];
  };

  @override
  bool shouldRepaint(MinesBoardPainter old) =>
      !identical(old.state, state) ||
      old.layout != layout ||
      !identical(old.colors, colors);

  @override
  bool shouldRebuildSemantics(MinesBoardPainter oldDelegate) =>
      shouldRepaint(oldDelegate) ||
      !identical(oldDelegate.l10n, l10n) ||
      oldDelegate.textDirection != textDirection ||
      oldDelegate.flagMode != flagMode;
}

// Painting is single-threaded, so these serve every cell (docs/ARCHITECTURE.md §9: reuse Paint).
final _fill = Paint();
final _line = Paint()
  ..style = PaintingStyle.stroke
  ..strokeCap = StrokeCap.round;
final _solid = Paint();
final _cloth = Path()
  ..moveTo(.42, .2)
  ..lineTo(.76, .35)
  ..lineTo(.42, .5)
  ..close();
