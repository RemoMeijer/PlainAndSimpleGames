import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:plainsimplegames_core/games/sudoku/grid.dart';

import '../../session/frame_measures.dart';
import 'pad.dart';

/// The board card's geometry (docs/look.md §13.3), for a card [size] points wide and high: its
/// corners, edge strip, the grid 5 pt inside it and the lines, all given at a 358 pt board and
/// scaled with it, lines never under 1 pt. Positions are in the card's own coordinates.
@immutable
final class SudokuBoardGeometry {
  const SudokuBoardGeometry(this.size);

  final double size;

  /// The board the look sheet gives its sizes at.
  static const _reference = 358.0;

  double get _scale => size / _reference;

  double get radius => 10 * _scale;

  /// The edge strip under the card, 4 pt at the reference board.
  double get edge => math.max(1, 4 * _scale);

  double get _inset => 5 * _scale;

  /// One cell's side.
  double get cell => math.max(0, (size - 2 * _inset) / 9);

  /// The grid of 81 cells.
  Rect get grid => Rect.fromLTWH(_inset, _inset, 9 * cell, 9 * cell);

  double get cellLine => 1;

  double get boxLine => math.max(1, 2.6 * _scale);

  Rect cellRect(int c) => Rect.fromLTWH(
    _inset + columnOf(c) * cell,
    _inset + rowOf(c) * cell,
    cell,
    cell,
  );

  /// Box [b]'s nine cells together.
  Rect boxRect(int b) => Rect.fromLTWH(
    _inset + b % 3 * 3 * cell,
    _inset + b ~/ 3 * 3 * cell,
    3 * cell,
    3 * cell,
  );

  /// The cell under [position], or null outside the grid.
  int? cellAt(Offset position) {
    if (cell <= 0) return null;
    final column = ((position.dx - _inset) / cell).floor();
    final row = ((position.dy - _inset) / cell).floor();
    if (column < 0 || row < 0 || column > 8 || row > 8) return null;
    return row * 9 + column;
  }

  @override
  bool operator ==(Object other) =>
      other is SudokuBoardGeometry && other.size == size;

  @override
  int get hashCode => size.hashCode;
}

/// Where the board and the number pad lie upright in the frame's board box (docs/games/sudoku.md
/// §10): the board square at the top, full width less the margins; the pad's two rows under it,
/// as wide as the board (or five touch-target keys, if wider); under the pad the toggles' row, as wide again (PO 2026-12-09: lined up
/// with the pad, Undo and New game alone in the frame's bottom corners). All lie together in
/// the middle of the box's height, which brings the pad toward the thumbs on a tall phone.
@immutable
final class SudokuUprightLayout {
  factory SudokuUprightLayout.fit(Size size) {
    final box = Size(size.width, size.height - bottom);
    final room = box.height - top - gap - padHeight(minKey) - _togglesRoom;
    final board = math.max(0.0, math.min(box.width - 2 * side, room));
    // Keys grow up to the drawn 50 pt while the height allows.
    final key = math.max(
      minKey,
      math.min(
        maxKey,
        (box.height - top - gap - board - rowGap - _togglesRoom) / 2,
      ),
    );
    final height = top + board + gap + padHeight(key) + _togglesRoom;
    final y = math.max(0.0, (box.height - height) / 2) + top;
    // On a short screen the board can be narrower than five touch-target keys: the pad and
    // the toggles then keep that width and stick out past the board.
    final width = math.min(math.max(board, minPadWidth), box.width - 2 * side);
    final x = (box.width - width) / 2;
    final pad = Rect.fromLTWH(x, y + board + gap, width, padHeight(key));
    return SudokuUprightLayout._(
      board: Rect.fromLTWH((box.width - board) / 2, y, board, board),
      pad: pad,
      toggles: Rect.fromLTWH(
        x,
        pad.bottom + togglesGap,
        width,
        SudokuToggle.height,
      ),
    );
  }

  const SudokuUprightLayout._({
    required this.board,
    required this.pad,
    required this.toggles,
  });

  /// In the box's coordinates.
  final Rect board, pad, toggles;

  /// Between the pad's lower row (past its edge strip) and the toggles.
  static const togglesGap = 12.0;

  static const _togglesRoom = togglesGap + SudokuToggle.height;

  /// The keys' height: at least the touch target, up to the drawing's 50 pt.
  static const minKey = 44.0;
  static const maxKey = 50.0;

  /// Between the pad's two rows, room for the upper row's edge strip.
  static const rowGap = 10.0;

  /// Under the board, past its edge strip and shadow.
  static const gap = 22.0;

  /// Above the board and at its sides; under the toggles, above the bottom row's chips.
  static const top = 14.0;
  static const bottom = 10.0;
  static const side = 16.0;

  static double padHeight(double key) => 2 * key + rowGap;

  /// Five touch-target keys and their gaps.
  static const minPadWidth = 5 * minKey + 4 * SudokuPad.gap;

  /// The board's side upright in a frame [box]: what `place` compares with sideways.
  static double boardIn(Size box) => SudokuUprightLayout.fit(box).board.width;
}

/// Sideways, the board lies between the rails at the area's full height, [margin] from its
/// top and bottom, and the right rail holds the pad (3 × 3 and Erase), its keys at least 44 pt.
abstract final class SudokuSideways {
  static const margin = 10.0;

  /// The right rail must hold three keys and their gaps.
  static const padRail =
      3 * SudokuUprightLayout.minKey + 2 * keyGap + 2 * frameRailPad;

  static const keyGap = 8.0;
}
