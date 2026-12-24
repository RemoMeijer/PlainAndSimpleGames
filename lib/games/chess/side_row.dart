import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:plainsimplegames_core/games/chess/options.dart';
import 'package:plainsimplegames_core/games/chess/pieces.dart';

import '../../l10n/app_localizations.dart';
import '../../retro/colors.dart';
import '../../retro/type.dart';
import 'piece_painter.dart';

/// What each side has taken from the other, read off a board (docs/games/chess.md §11), and
/// the material between them.
///
/// The board doesn't say what was captured, only what is left, so a side's missing pieces
/// count as captured, with its pieces beyond the starting set counted as promoted pawns. Only a
/// promoted piece that was itself captured later reads as a captured pawn; the balance is
/// exact either way.
@immutable
final class ChessMaterial {
  factory ChessMaterial.of(List<int> board) {
    final counts = [List.filled(7, 0), List.filled(7, 0)];
    for (final piece in board) {
      if (piece != empty) counts[piece >> 3][piece & 7]++;
    }
    var balance = 0;
    for (var type = pawn; type <= queen; type++) {
      balance += (counts[0][type] - counts[1][type]) * _points[type];
    }
    return ChessMaterial._(
      takenFromBlack: _missing(counts[1], black),
      takenFromWhite: _missing(counts[0], 0),
      balance: balance,
    );
  }

  const ChessMaterial._({
    required this.takenFromBlack,
    required this.takenFromWhite,
    required this.balance,
  });

  /// The black pieces White has captured, and the white ones Black has, most valuable first.
  final List<int> takenFromBlack, takenFromWhite;

  /// White's material less Black's, in pawns.
  final int balance;

  /// The pieces [side] has captured.
  List<int> capturedBy(ChessSide side) =>
      side == ChessSide.white ? takenFromBlack : takenFromWhite;

  /// How many points of material [side] is ahead, or 0.
  int aheadOf(ChessSide side) =>
      math.max(0, side == ChessSide.white ? balance : -balance);

  /// The usual count, which players know: what "+2" means beside the board.
  static const _points = [0, 1, 3, 3, 5, 9, 0];

  static const _start = [0, 8, 2, 2, 2, 1, 1];

  /// Most valuable first (look.md §13.4); the bishop before the knight, as the bot values them.
  static const _order = [queen, rook, bishop, knight, pawn];

  /// The pieces of [colour] missing from its starting set, as `pieces.dart` numbers them.
  static List<int> _missing(List<int> counts, int colour) {
    var promoted = 0;
    for (var type = knight; type <= queen; type++) {
      promoted += math.max(0, counts[type] - _start[type]);
    }
    int missing(int type) => type == pawn
        ? math.max(0, _start[pawn] - counts[pawn] - promoted)
        : math.max(0, _start[type] - counts[type]);
    return [
      for (final type in _order)
        for (var i = 0; i < missing(type); i++) colour | type,
    ];
  }
}

/// One side's thin row beside the board (look.md §13.4): its name (Bot, You; White, Black),
/// the pieces it has captured at 20 pt from the most valuable down, overlapping, the material
/// it is ahead ("+2"), and while the bot thinks, the thinking mark at the row's far end.
///
/// Upright the row is as wide as the board; [stacked], in a sideways rail, the pieces go
/// under the name. A screen reader hears the row as one sentence, and the thinking mark on
/// its own.
class ChessSideRow extends StatelessWidget {
  const ChessSideRow({
    required this.name,
    required this.captured,
    required this.ahead,
    required this.thinking,
    this.stacked = false,
    super.key,
  });

  /// In normal case, from the ARB files; shown in capitals.
  final String name;

  /// The pieces this side has taken, most valuable first.
  final List<int> captured;
  final int ahead;
  final bool thinking;
  final bool stacked;

  static const pieceSize = 20.0;
  static const step = 13.0;

  /// The row's height upright with [scaler], the system text scale: the captured pieces, or
  /// the text where it is taller.
  static double heightFor(TextScaler scaler) =>
      math.max(pieceSize, scaler.scale(_aheadStyle.fontSize!) * 1.4);

  /// The height of a [stacked] row with [scaler]: the name, and the pieces under it.
  static double stackedHeightFor(TextScaler scaler) =>
      scaler.scale(_nameStyle.fontSize!) * 1.4 + _underName + heightFor(scaler);

  static const _underName = 6.0;

  /// The label style of look.md §13.4: Nunito 750, 10 pt, 0.24 em.
  static const _nameStyle = TextStyle(
    fontFamily: RetroType.fontFamily,
    fontSize: 10,
    fontWeight: FontWeight(750),
    letterSpacing: 10 * 0.24,
  );

  /// The material ahead: Nunito 800 at 11 pt, tabular.
  static const _aheadStyle = TextStyle(
    fontFamily: RetroType.fontFamily,
    fontSize: 11,
    fontWeight: FontWeight.w800,
    fontFeatures: [FontFeature.tabularFigures()],
  );

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = RetroColors.of(context);
    final label = Text(
      name.toUpperCase(),
      style: _nameStyle.copyWith(color: colors.hud),
      maxLines: 1,
    );
    final pieces = SizedBox(
      width: captured.isEmpty ? 0 : pieceSize + step * (captured.length - 1),
      height: pieceSize,
      child: Stack(
        children: [
          for (final (i, piece) in captured.indexed)
            Positioned(
              left: i * step,
              top: 0,
              child: ChessPieceView(piece: piece, size: pieceSize),
            ),
        ],
      ),
    );
    final lead = ahead == 0
        ? null
        : Text(
            l10n.chessAhead(ahead),
            style: _aheadStyle.copyWith(color: colors.hudSoft),
          );
    final taken = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        pieces,
        if (lead != null) ...[const SizedBox(width: 6), lead],
      ],
    );
    final summary = Semantics(
      container: true,
      label: l10n.chessSideLabel(name, _capturedText(l10n), ahead),
      excludeSemantics: true,
      child: stacked
          ? Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                label,
                const SizedBox(height: _underName),
                taken,
              ],
            )
          : Row(
              mainAxisSize: MainAxisSize.min,
              children: [label, const SizedBox(width: 10), taken],
            ),
    );
    final mark = thinking
        ? Semantics(
            container: true,
            label: l10n.chessThinking,
            child: ThinkingMark(color: colors.hud),
          )
        : null;
    if (stacked) {
      return FittedBox(
        fit: BoxFit.scaleDown,
        alignment: Alignment.topLeft,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            summary,
            if (mark != null) ...[const SizedBox(width: 10), mark],
          ],
        ),
      );
    }
    return Row(
      children: [
        Expanded(
          child: Align(
            alignment: Alignment.centerLeft,
            child: FittedBox(fit: BoxFit.scaleDown, child: summary),
          ),
        ),
        if (mark != null) ...[const SizedBox(width: 10), mark],
      ],
    );
  }

  /// "a queen, 2 pawns", or "nothing".
  String _capturedText(AppLocalizations l10n) {
    int count(int type) => captured.where((p) => p & 7 == type).length;
    final parts = [
      for (final (type, words) in [
        (queen, l10n.chessCapturedQueens),
        (rook, l10n.chessCapturedRooks),
        (bishop, l10n.chessCapturedBishops),
        (knight, l10n.chessCapturedKnights),
        (pawn, l10n.chessCapturedPawns),
      ])
        if (count(type) case final n when n > 0) words(n),
    ];
    return parts.isEmpty ? l10n.chessCapturedNothing : parts.join(', ');
  }
}

/// The bot's thinking mark (sheet §9): three small dots, standing still. Still rather than
/// pulsing, so nothing ticks while the bot works out its move in its own isolate.
class ThinkingMark extends StatelessWidget {
  const ThinkingMark({required this.color, super.key});

  final Color color;

  static const _dot = 5.0;
  static const _gap = 4.0;

  @override
  Widget build(BuildContext context) => CustomPaint(
    size: const Size(3 * _dot + 2 * _gap, _dot),
    painter: _DotsPainter(color),
  );
}

class _DotsPainter extends CustomPainter {
  _DotsPainter(Color color) : _paint = Paint()..color = color;

  final Paint _paint;

  @override
  void paint(Canvas canvas, Size size) {
    const r = ThinkingMark._dot / 2;
    for (var i = 0; i < 3; i++) {
      canvas.drawCircle(
        Offset(
          r + i * (ThinkingMark._dot + ThinkingMark._gap),
          size.height / 2,
        ),
        r,
        _paint,
      );
    }
  }

  @override
  bool shouldRepaint(_DotsPainter old) => old._paint.color != _paint.color;
}
