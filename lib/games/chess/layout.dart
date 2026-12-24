import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:plainsimplegames_core/games/chess/pieces.dart';

/// The board card's geometry (docs/look.md §13.4), for a card [size] points wide and high: its
/// corners and edge strip, the printed margin with the coordinates, and the 64 squares in it,
/// all given at a 360 pt board and scaled with it. Positions are in the card's own coordinates.
///
/// [flipped] puts Black at the bottom (sheet §9: the player's side is at the bottom): the
/// files then run h to a from the left and the ranks 1 to 8 from the top.
@immutable
final class ChessBoardGeometry {
  const ChessBoardGeometry(this.size, {this.flipped = false});

  final double size;
  final bool flipped;

  /// The board the look sheet gives its sizes at.
  static const reference = 360.0;

  double get _scale => size / reference;

  double get radius => 10 * _scale;

  /// The edge strip under the card, 4 pt at the reference board.
  double get edge => math.max(1, 4 * _scale);

  /// The printed margin around the squares, 12 pt at the reference board: it holds the
  /// coordinates.
  double get margin => 12 * _scale;

  /// One square's side: 42 pt at the reference board.
  double get square => math.max(0, (size - 2 * margin) / 8);

  /// The 64 squares together.
  Rect get squares => Rect.fromLTWH(margin, margin, 8 * square, 8 * square);

  /// The column (0 at the left) and row (0 at the top) where [s] is shown.
  int columnOf(int s) => flipped ? 7 - fileOf(s) : fileOf(s);
  int rowOf(int s) => flipped ? rankOf(s) : 7 - rankOf(s);

  Rect squareRect(int s) => Rect.fromLTWH(
    margin + columnOf(s) * square,
    margin + rowOf(s) * square,
    square,
    square,
  );

  /// The square under [position], or null outside the squares (on the margin or off the card).
  int? squareAt(Offset position) {
    if (square <= 0) return null;
    final column = ((position.dx - margin) / square).floor();
    final row = ((position.dy - margin) / square).floor();
    if (column < 0 || row < 0 || column > 7 || row > 7) return null;
    final file = flipped ? 7 - column : column;
    final rank = flipped ? row : 7 - row;
    return rank * 8 + file;
  }

  /// The coordinates' size: Nunito at 0.2 of a square (8.4 pt at the reference board).
  double get coordinateSize => .2 * square;

  /// Where the letter of [file] is centred: under its column, in the bottom margin.
  Offset fileLabelCentre(int file) => Offset(
    margin + (flipped ? 7 - file : file) * square + square / 2,
    size - margin / 2,
  );

  /// Where the number of [rank] is centred: beside its row, in the left margin.
  Offset rankLabelCentre(int rank) => Offset(
    margin / 2,
    margin + (flipped ? rank : 7 - rank) * square + square / 2,
  );

  /// How far a picked-up piece rises: 8 % of a square (look.md §13.4).
  double get lift => .08 * square;

  /// How much the shadows drawn at a 42 pt square scale by.
  double get shadowScale => square / 42;

  @override
  bool operator ==(Object other) =>
      other is ChessBoardGeometry &&
      other.size == size &&
      other.flipped == flipped;

  @override
  int get hashCode => Object.hash(size, flipped);
}
