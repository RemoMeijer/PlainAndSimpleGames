import 'dart:math' as math;

import 'package:flutter/animation.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:plainsimplegames_core/games/chess/move.dart';
import 'package:plainsimplegames_core/games/chess/pieces.dart';
import 'package:plainsimplegames_core/games/chess/state.dart';

import '../../l10n/app_localizations.dart';
import '../../retro/grain.dart';
import '../../retro/surface.dart';
import '../../retro/type.dart';
import 'colors.dart';
import 'layout.dart';
import 'piece_painter.dart';

/// The ARB keyword of [piece] for `chessPiece`: `whitePawn` … `blackKing`, or `empty`.
String pieceKeyword(int piece) {
  if (piece == empty) return 'empty';
  final side = piece & black == 0 ? 'white' : 'black';
  const types = ['', 'Pawn', 'Knight', 'Bishop', 'Rook', 'Queen', 'King'];
  return '$side${types[piece & 7]}';
}

/// What a square's screen-reader label adds after its piece (sheet §11).
enum SquareMark { none, check, move, capture }

/// The screen-reader label of [square] in [state] with [mark] (docs/games/chess.md §11):
/// "e4, white knight", "e5, empty, can move here", "g8, black king, in check".
String chessSquareLabel(
  AppLocalizations l10n,
  ChessState state,
  int square,
  SquareMark mark,
) => l10n.chessSquare(
  l10n.chessFile(_fileNames[fileOf(square)]),
  rankOf(square) + 1,
  l10n.chessPiece(pieceKeyword(state.board[square])),
  mark.name,
);

/// The `chessFile` keywords, file 0 first.
const _fileNames = ['a', 'b', 'c', 'd', 'e', 'f', 'g', 'h'];

/// The sideways offset of the small shake [t] of the way through (look.md §10.5): 0 → −3 → 3 →
/// −1.5 → 0 pt, at a 42 pt square.
double shakeOffset(double t) {
  const keys = [0.0, -3.0, 3.0, -1.5, 0.0];
  final at = Curves.easeOut.transform(t.clamp(0.0, 1.0)) * (keys.length - 1);
  final i = math.min(at.floor(), keys.length - 2);
  return keys[i] + (keys[i + 1] - keys[i]) * (at - i);
}

/// The shake of look.md §10.5 is 170 ms long.
const shakeDuration = Duration(milliseconds: 170);

/// The board in one painter (docs/games/chess.md §11, look.md §13.4): the card with its edge
/// strip and shadow, the wood squares, the last move's tint, the check mark, the dots and rings
/// of the selected piece, the coordinates in the margin, and the pieces standing on the board
/// with their soft shadow. Each square is one semantics node with a tap.
///
/// Pieces in [hidden] are drawn by [ChessFloatingPainter] above the board instead (picked up,
/// held or sliding). It repaints when the state, the marks or the colours change, and while
/// [shake] or [fade] runs; both are stopped at rest, so nothing ticks while the board is idle.
class ChessBoardPainter extends CustomPainter {
  ChessBoardPainter({
    required this.state,
    required this.geometry,
    required this.colors,
    required this.l10n,
    required this.textDirection,
    this.onTap,
    this.lastMove,
    this.selected,
    this.targets = const {},
    this.check,
    this.hidden = const {},
    this.shaken,
    this.shake,
    this.fading,
    this.fade,
  }) : super(repaint: Listenable.merge([RetroGrain.tile, ?shake, ?fade]));

  final ChessState state;
  final ChessBoardGeometry geometry;
  final ChessColors colors;
  final AppLocalizations l10n;
  final TextDirection textDirection;

  /// Called with a square a screen reader activates; null while the board takes no moves.
  final void Function(int square)? onTap;

  /// Its two squares are tinted.
  final ChessMove? lastMove;

  /// The picked-up piece's square, tinted as the last move.
  final int? selected;

  /// Where the selected piece may go: a dot on an empty square, a ring around a piece.
  final Set<int> targets;

  /// The square of the king in check, if any.
  final int? check;

  /// Squares whose piece is not drawn here.
  final Set<int> hidden;

  /// The square [shake] shakes, if any.
  final int? shaken;
  final Animation<double>? shake;

  /// A captured piece fading out on its square while the move that took it slides; [fade] runs
  /// from 0 (just taken) to 1 (gone).
  final ({int piece, int square})? fading;
  final Animation<double>? fade;

  @override
  void paint(Canvas canvas, Size size) {
    final g = geometry;
    final side = g.square;
    if (side <= 0) return;
    _surface(colors, g.edge).paint(
      canvas,
      RRect.fromRectAndRadius(
        Offset.zero & Size.square(g.size),
        Radius.circular(g.radius),
      ),
    );
    canvas.drawRect(g.squares, _fill..color = colors.woodLight);
    _fill.color = colors.woodDark;
    for (var s = 0; s < 64; s++) {
      // a1 is dark: a square whose file and rank add up to an even number.
      if ((fileOf(s) + rankOf(s)).isEven) {
        canvas.drawRect(g.squareRect(s), _fill);
      }
    }
    // The squares are printed on the card: the grain lies over them too (§4.3).
    RetroGrain.paintOver(
      canvas,
      RRect.fromRectAndRadius(g.squares, Radius.zero),
    );

    _fill.color = colors.lastMove;
    for (final s in {?lastMove?.from, ?lastMove?.to, ?selected}) {
      canvas.drawRect(g.squareRect(s), _fill);
    }
    if (check case final king?) _check(canvas, g.squareRect(king));
    _fill.color = colors.mark;
    for (final s in targets) {
      final rect = g.squareRect(s);
      if (state.board[s] == empty) {
        canvas.drawCircle(rect.center, .15 * side, _fill);
      } else {
        canvas.drawCircle(
          rect.center,
          .435 * side,
          _ring
            ..color = colors.mark
            ..strokeWidth = .085 * side,
        );
      }
    }
    _coordinates(canvas);
    _pieces(canvas);
  }

  /// The red disc under the king and the corner of the square, a shape as well as a colour
  /// (§14): Sudoku's clash corner.
  void _check(Canvas canvas, Rect rect) {
    canvas.drawCircle(
      rect.center,
      .45 * rect.width,
      _fill..color = colors.checkDisc,
    );
    final corner = .3 * rect.width;
    canvas.drawPath(
      Path()
        ..moveTo(rect.right - corner, rect.top)
        ..lineTo(rect.right, rect.top)
        ..lineTo(rect.right, rect.top + corner)
        ..close(),
      _fill..color = colors.checkCorner,
    );
  }

  void _coordinates(Canvas canvas) {
    final g = geometry;
    _sizeTo(g.coordinateSize);
    for (var i = 0; i < 8; i++) {
      final file = _text(l10n.chessFile(_fileNames[i]), g.coordinateSize);
      final rank = _text('${i + 1}', g.coordinateSize);
      file.paint(
        canvas,
        g.fileLabelCentre(i) - Offset(file.width / 2, file.height / 2),
      );
      rank.paint(
        canvas,
        g.rankLabelCentre(i) - Offset(rank.width / 2, rank.height / 2),
      );
    }
  }

  void _pieces(Canvas canvas) {
    final g = geometry;
    final dx = shaken != null && shake != null
        ? shakeOffset(shake!.value) * g.shadowScale
        : 0.0;
    final standing = <(int, Rect)>[
      for (var s = 0; s < 64; s++)
        if (state.board[s] != empty && !hidden.contains(s))
          (
            state.board[s],
            s == shaken ? g.squareRect(s).translate(dx, 0) : g.squareRect(s),
          ),
    ];
    final gone = fading;
    final opacity = 1.0 - (fade?.value ?? 1);
    if (gone != null && opacity > 0) {
      canvas.saveLayer(
        g.squareRect(gone.square).inflate(g.square / 4),
        Paint()..color = Color.fromRGBO(0, 0, 0, opacity),
      );
      final at = (gone.piece, g.squareRect(gone.square));
      paintPieceShadows(canvas, [at], restingShadow(colors), g.shadowScale);
      paintPiece(canvas, at.$1, at.$2, colors);
      canvas.restore();
    }
    paintPieceShadows(canvas, standing, restingShadow(colors), g.shadowScale);
    for (final (piece, rect) in standing) {
      paintPiece(canvas, piece, rect, colors);
    }
  }

  /// [text] in the coordinates' style at [fontSize], laid out once per board size and colour
  /// (docs/ARCHITECTURE.md §9).
  TextPainter _text(
    String text,
    double fontSize,
  ) => _texts[(text, colors.coordinates)] ??= TextPainter(
    text: TextSpan(
      text: text,
      style: TextStyle(
        fontFamily: RetroType.fontFamily,
        fontSize: fontSize,
        fontWeight: FontWeight.w700,
        color: colors.coordinates,
        height: 1,
        leadingDistribution: TextLeadingDistribution.even,
      ),
    ),
    textDirection: TextDirection.ltr,
    // Sized from the square, not the system text scale, like card indices (§5).
    textScaler: TextScaler.noScaling,
    maxLines: 1,
  )..layout();

  /// Drops the laid-out text of another board size: one board size paints at a time.
  static void _sizeTo(double fontSize) {
    if (fontSize == _textSize) return;
    for (final painter in _texts.values) {
      painter.dispose();
    }
    _texts.clear();
    _textSize = fontSize;
  }

  static final _texts = <(String, Color), TextPainter>{};
  static double _textSize = 0;

  static SurfacePaints _surface(ChessColors colors, double edge) =>
      _surfaces[(colors, edge)] ??= SurfacePaints(
        face: colors.board,
        edge: colors.boardEdge,
        edgeHeight: edge,
        // A card's resting shadow, `1 3 5 shadow` (look.md §4.2), as Sudoku's board.
        resting: [
          BoxShadow(
            color: colors.shadow,
            offset: const Offset(1, 3),
            blurRadius: 5,
          ),
        ],
      );

  static final _surfaces = <(ChessColors, double), SurfacePaints>{};

  /// What [square]'s label adds after its piece.
  SquareMark _markOf(int square) => square == check
      ? SquareMark.check
      : !targets.contains(square)
      ? SquareMark.none
      : state.board[square] == empty
      ? SquareMark.move
      : SquareMark.capture;

  @override
  SemanticsBuilderCallback get semanticsBuilder => (size) {
    final g = geometry;
    // Screen order: the top row first, each row from the left.
    final squares = [for (var s = 0; s < 64; s++) s]
      ..sort(
        (a, b) => g.rowOf(a) != g.rowOf(b)
            ? g.rowOf(a) - g.rowOf(b)
            : g.columnOf(a) - g.columnOf(b),
      );
    final tap = onTap;
    return [
      for (final s in squares)
        CustomPainterSemantics(
          rect: g.squareRect(s),
          properties: SemanticsProperties(
            label: chessSquareLabel(l10n, state, s, _markOf(s)),
            selected: s == selected,
            textDirection: textDirection,
            onTap: tap == null ? null : () => tap(s),
          ),
        ),
    ];
  };

  @override
  bool shouldRepaint(ChessBoardPainter old) =>
      !identical(old.state, state) ||
      old.geometry != geometry ||
      !identical(old.colors, colors) ||
      old.lastMove != lastMove ||
      old.selected != selected ||
      !setEquals(old.targets, targets) ||
      old.check != check ||
      !setEquals(old.hidden, hidden) ||
      old.shaken != shaken ||
      old.shake != shake ||
      old.fading != fading ||
      old.fade != fade;

  @override
  bool shouldRebuildSemantics(ChessBoardPainter oldDelegate) =>
      !identical(oldDelegate.state, state) ||
      oldDelegate.geometry != geometry ||
      oldDelegate.selected != selected ||
      !setEquals(oldDelegate.targets, targets) ||
      oldDelegate.check != check ||
      (oldDelegate.onTap == null) != (onTap == null) ||
      !identical(oldDelegate.l10n, l10n) ||
      oldDelegate.textDirection != textDirection;
}

/// A piece drawn above the board: picked up, held by a finger, or sliding. [rect] is the square
/// it fills, not yet lifted; [lift] runs from 0 (standing) to 1 (picked up).
typedef FloatingPiece = ({int piece, Rect rect, double lift});

/// The pieces above the board, in their own layer so a drag repaints only them (sheet §11).
/// A picked-up piece rises 8 % of a square with the lifted shadow (look.md §13.4).
class ChessFloatingPainter extends CustomPainter {
  ChessFloatingPainter({
    required this.pieces,
    required this.geometry,
    required this.colors,
    super.repaint,
  });

  /// Read at each paint: the poses change with every frame of a drag or a slide.
  final List<FloatingPiece> Function() pieces;
  final ChessBoardGeometry geometry;
  final ChessColors colors;

  @override
  void paint(Canvas canvas, Size size) {
    final g = geometry;
    for (final (:piece, :rect, :lift) in pieces()) {
      final up = rect.translate(0, -lift * g.lift);
      paintPieceShadows(
        canvas,
        [(piece, up)],
        lerpShadow(restingShadow(colors), liftedShadow(colors), lift),
        g.shadowScale,
      );
      paintPiece(canvas, piece, up, colors);
    }
  }

  @override
  bool shouldRepaint(ChessFloatingPainter old) =>
      old.pieces != pieces ||
      old.geometry != geometry ||
      !identical(old.colors, colors);
}

// Painting is single-threaded, so these serve every square (docs/ARCHITECTURE.md §9: reuse Paint).
final _fill = Paint();
final _ring = Paint()..style = PaintingStyle.stroke;
