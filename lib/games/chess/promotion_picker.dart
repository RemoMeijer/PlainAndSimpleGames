import 'package:flutter/widgets.dart';
import 'package:plainsimplegames_core/games/chess/move.dart';
import 'package:plainsimplegames_core/games/chess/pieces.dart';

import '../../l10n/app_localizations.dart';
import '../../retro/chip_button.dart';
import '../../retro/colors.dart';
import '../../retro/printed_card.dart';
import '../../retro/shape.dart';
import '../../retro/type.dart';
import 'piece_painter.dart';

/// The promotion card over [square] of the board [link] follows ([board] points wide), kept
/// inside the board, above a barrier that cancels on a tap anywhere else (sheet §9). It lies
/// in the screen's overlay so the barrier covers the whole screen, not just the board.
class ChessPromotionOverlay extends StatelessWidget {
  const ChessPromotionOverlay({
    required this.link,
    required this.board,
    required this.square,
    required this.white,
    required this.onPick,
    required this.onCancel,
    super.key,
  });

  final LayerLink link;
  final double board;
  final Rect square;

  /// See [ChessPromotionPicker].
  final bool white;
  final ValueChanged<int> onPick;
  final VoidCallback onCancel;

  @override
  Widget build(BuildContext context) => Positioned.fill(
    child: Stack(
      children: [
        Positioned.fill(
          child: ModalBarrier(
            onDismiss: onCancel,
            semanticsLabel: AppLocalizations.of(context).sessionCancel,
          ),
        ),
        CompositedTransformFollower(
          link: link,
          showWhenUnlinked: false,
          child: SizedBox.square(
            dimension: board,
            child: CustomSingleChildLayout(
              delegate: _OverSquare(square),
              // A board narrower than the card (a small phone sideways, a split screen) gets a
              // smaller card: what hangs over the board's side would take no taps.
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: ChessPromotionPicker(white: white, onPick: onPick),
              ),
            ),
          ),
        ),
      ],
    ),
  );
}

/// Lays the card over [square], centred on it, kept inside the board.
class _OverSquare extends SingleChildLayoutDelegate {
  _OverSquare(this.square);

  final Rect square;

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints constraints) =>
      constraints.loosen();

  @override
  Offset getPositionForChild(Size size, Size child) {
    double within(double centre, double extent, double room) =>
        (centre - extent / 2).clamp(0, (room - extent).clamp(0, room));
    return Offset(
      within(square.center.dx, child.width, size.width),
      within(square.center.dy, child.height, size.height),
    );
  }

  @override
  bool shouldRelayout(_OverSquare old) => old.square != square;
}

/// The small printed card that asks what a pawn on the last rank becomes (docs/games/chess.md
/// §9, look.md §13.4): `paper` with grain, radius `radiusLid`, the win card's edge strip and
/// shadow, a caption, and four chips (queen, rook, bishop, knight) drawn in the mover's colours.
/// Nothing on it is the accent: it is not the screen's one loud thing.
class ChessPromotionPicker extends StatelessWidget {
  const ChessPromotionPicker({
    required this.white,
    required this.onPick,
    super.key,
  });

  /// Whether the pawn is White's.
  final bool white;

  /// Called with the promotion value of the chosen piece (`promoteToQueen` …, `move.dart`).
  final ValueChanged<int> onPick;

  /// A chip's side as drawn, past the 44 pt touch target; the piece fills it but [_inset].
  static const chip = 52.0;
  static const _inset = 3.0;
  static const _gap = 8.0;
  static const _padding = 14.0;

  /// The choices, most wanted first.
  static const _choices = [
    (promoteToQueen, queen, 'queen'),
    (promoteToRook, rook, 'rook'),
    (promoteToBishop, bishop, 'bishop'),
    (promoteToKnight, knight, 'knight'),
  ];

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = RetroColors.of(context);
    // The win caption's style (look.md §5): ink at 55 %, spaced capitals.
    final caption = RetroType.winCaption.copyWith(
      color: colors.ink.withValues(alpha: .55),
    );
    return CustomPaint(
      painter: PrintedCardPainter(colors, radius: RetroShape.radiusLid),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          _padding,
          11,
          _padding,
          _padding + RetroShape.edgeChip,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              // Tracking adds space after the last letter; the same on the left keeps it centred.
              padding: EdgeInsets.only(left: caption.letterSpacing!),
              child: Text(
                l10n.chessPromoteTo.toUpperCase(),
                style: caption,
                textAlign: TextAlign.center,
              ),
            ),
            const SizedBox(height: 8),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final (i, (value, type, name)) in _choices.indexed) ...[
                  if (i > 0) const SizedBox(width: _gap),
                  RetroChipButton(
                    semanticLabel: l10n.chessPromotionPiece(name),
                    icon: SizedBox.square(
                      dimension: chip,
                      child: Padding(
                        padding: const EdgeInsets.all(_inset),
                        child: ChessPieceView(
                          piece: white ? type : black | type,
                          size: chip - 2 * _inset,
                        ),
                      ),
                    ),
                    onPressed: () => onPick(value),
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }
}
