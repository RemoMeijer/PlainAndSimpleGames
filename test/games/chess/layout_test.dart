import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plainsimplegames/games/chess/layout.dart';
import 'package:plainsimplegames_core/games/chess/fen.dart';

void main() {
  test(
    'the reference board: 12 pt margin, 42 pt squares, 8.4 pt coordinates',
    () {
      const g = ChessBoardGeometry(360);
      expect(g.margin, 12);
      expect(g.square, 42);
      expect(g.radius, 10);
      expect(g.edge, 4);
      expect(g.coordinateSize, closeTo(8.4, 1e-9));
      expect(g.lift, closeTo(3.36, 1e-9));
      expect(g.squares, const Rect.fromLTWH(12, 12, 336, 336));
    },
  );

  test('everything scales with the board; the edge strip never under 1 pt', () {
    for (final size in [256.0, 300.0, 412.0]) {
      final g = ChessBoardGeometry(size);
      expect(g.square, closeTo(42 * size / 360, 1e-9));
      expect(g.squares.right, closeTo(size - g.margin, 1e-9));
    }
    expect(const ChessBoardGeometry(60).edge, 1);
  });

  test('White at the bottom: a1 bottom left, h8 top right; flipped the other way round', () {
    const g = ChessBoardGeometry(360);
    expect(g.squareRect(squareNamed('a1')).bottomLeft, const Offset(12, 348));
    expect(g.squareRect(squareNamed('h8')).topRight, const Offset(348, 12));
    const f = ChessBoardGeometry(360, flipped: true);
    expect(f.squareRect(squareNamed('a1')).topRight, const Offset(348, 12));
    expect(f.squareRect(squareNamed('h8')).bottomLeft, const Offset(12, 348));
  });

  test(
    'a touch maps to the square under it, at several sizes and both ways up',
    () {
      for (final size in [256.0, 343.0, 360.0, 412.0]) {
        for (final flipped in [false, true]) {
          final g = ChessBoardGeometry(size, flipped: flipped);
          for (var s = 0; s < 64; s++) {
            final r = g.squareRect(s);
            expect(g.squareAt(r.center), s);
            expect(g.squareAt(r.topLeft + const Offset(.01, .01)), s);
            expect(g.squareAt(r.bottomRight - const Offset(.01, .01)), s);
          }
          // The margin and outside the card are no square.
          expect(g.squareAt(Offset(g.margin / 2, size / 2)), isNull);
          expect(g.squareAt(Offset(size / 2, size - g.margin / 2)), isNull);
          expect(g.squareAt(Offset(size / 2, -5)), isNull);
          expect(g.squareAt(Offset(size + 5, size / 2)), isNull);
        }
      }
    },
  );

  test('coordinates sit in the margin, centred on their column and row', () {
    for (final flipped in [false, true]) {
      final g = ChessBoardGeometry(360, flipped: flipped);
      for (var i = 0; i < 8; i++) {
        final file = g.fileLabelCentre(i);
        expect(file.dx, g.squareRect(i).center.dx, reason: 'under file $i');
        expect(file.dy, 354);
        final rank = g.rankLabelCentre(i);
        expect(rank.dy, g.squareRect(i * 8).center.dy, reason: 'by rank $i');
        expect(rank.dx, 6);
      }
    }
    // White at the bottom: a on the left, 1 at the bottom.
    const g = ChessBoardGeometry(360);
    expect(g.fileLabelCentre(0).dx, 33);
    expect(g.rankLabelCentre(0).dy, 327);
  });
}
