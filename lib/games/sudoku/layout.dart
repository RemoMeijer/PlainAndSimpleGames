import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:plainsimplegames_core/games/sudoku/grid.dart';

import '../../session/frame_measures.dart';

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
/// as wide as the board. The two lie together in the middle of the box's height, which brings
/// the pad toward the thumbs on a tall phone.
@immutable
final class SudokuUprightLayout {
  factory SudokuUprightLayout.fit(Size size) {
    // The frame keeps room for 44 pt chips under the box; the toggles' hollows are taller.
    final box = Size(size.width, size.height - bottom);
    final room = box.height - top - gap - padHeight(minKey);
    final board = math.max(0.0, math.min(box.width - 2 * side, room));
    // Keys grow up to the drawn 50 pt while the height allows.
    final key = math.max(
      minKey,
      math.min(maxKey, (box.height - top - gap - board - rowGap) / 2),
    );
    final height = top + board + gap + padHeight(key);
    final y = math.max(0.0, (box.height - height) / 2) + top;
    final x = (box.width - board) / 2;
    return SudokuUprightLayout._(
      board: Rect.fromLTWH(x, y, board, board),
      pad: Rect.fromLTWH(x, y + board + gap, board, padHeight(key)),
    );
  }

  const SudokuUprightLayout._({required this.board, required this.pad});

  /// In the box's coordinates.
  final Rect board, pad;

  /// The keys' height: at least the touch target, up to the drawing's 50 pt.
  static const minKey = 44.0;
  static const maxKey = 50.0;

  /// Between the pad's two rows, room for the upper row's edge strip.
  static const rowGap = 10.0;

  /// Under the board, past its edge strip and shadow.
  static const gap = 22.0;

  /// Above the board and at its sides; under the pad, above the bottom row's hollows.
  static const top = 14.0;
  static const bottom = 10.0;
  static const side = 16.0;

  static double padHeight(double key) => 2 * key + rowGap;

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
