import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';
import 'package:plainsimplegames_core/games/chess/move.dart';
import 'package:plainsimplegames_core/games/chess/pieces.dart';
import 'package:plainsimplegames_core/games/chess/rules.dart';
import 'package:plainsimplegames_core/games/chess/state.dart';

import '../../l10n/app_localizations.dart';
import 'board_painter.dart';
import 'colors.dart';
import 'input.dart';
import 'layout.dart';
import 'motion.dart';
import 'promotion_picker.dart';

const _rules = ChessRules();

/// The chess board (docs/games/chess.md §9, §11; look.md §13.4): one painter for the board and
/// the pieces standing on it, one layer above it for a piece that is picked up, held or
/// sliding, and one gesture detector; a touch maps to its square by arithmetic.
///
/// Tap a piece and then a dot, or drag it; a promotion asks for the piece on a small card over
/// the square. The board hands the move to [onMove] and never plays it itself: it shows the
/// [state] it is given. A tap or drop the rules refuse shakes the piece or slides it back and
/// calls [onCant] (the screen plays the "can't" sound). When [state] changes, a move given as
/// [lastMove] slides into place and a captured piece fades.
///
/// It is as big as the square that fits its constraints; the card's edge strip and shadow
/// paint just below that box.
class ChessBoard extends StatefulWidget {
  const ChessBoard({
    required this.state,
    required this.onMove,
    this.lastMove,
    this.flipped = false,
    this.enabled = true,
    this.onCant,
    super.key,
  });

  final ChessState state;

  /// Called with a legal move the player made.
  final ValueChanged<ChessMove> onMove;

  /// The move that led to [state]: its squares are tinted, and it slides in when [state] changes.
  final ChessMove? lastMove;

  /// Black at the bottom: the player's side is at the bottom (sheet §9).
  final bool flipped;

  /// Off while the bot thinks: taps and drags do nothing and the selection goes (sheet §9).
  final bool enabled;

  /// Called with the square of a piece that refused a tap, or that slid back after a drop.
  final ValueChanged<int>? onCant;

  @override
  State<ChessBoard> createState() => _ChessBoardState();
}

/// The piece above the board: its [square], how far a finger or a slide has moved it from
/// there, and how far it is lifted (0–1).
typedef _Held = ({int square, Offset offset, double lift});

class _ChessBoardState extends State<ChessBoard> with TickerProviderStateMixin {
  late ChessMoves _moves = ChessMoves.of(widget.state);
  late int? _check = _checkOf(widget.state);

  int? _selected;
  bool _dragging = false;

  /// A pawn on the last rank waiting for the player's pick.
  ({int from, int to})? _promotion;

  final _held = ValueNotifier<_Held?>(null);

  /// Lifts, settles and slides [_held] from [_from] to [_to].
  late final _hold = AnimationController(vsync: this)..addListener(_holdStep);
  _Held? _from, _to;

  /// Each new animation of [_held] takes a number, so the end of an older one does nothing.
  int _run = 0;

  int? _shaken;
  late final _shake = AnimationController(vsync: this, duration: shakeDuration);

  /// The move that just came in sliding, while [_slide] runs.
  MoveSlide? _sliding;
  late final _slide = AnimationController(vsync: this, duration: slideDuration)
    ..addStatusListener(_slideStatus);

  /// The move this board handed over, and whether its piece was still standing on its own
  /// square then (a tap) rather than already on the target (a drop or a promotion).
  ({ChessMove move, bool fromItsSquare})? _handed;

  late final _floatRepaint = Listenable.merge([_held, _slide]);
  final _portal = OverlayPortalController();
  final _link = LayerLink();
  ChessBoardGeometry _geometry = const ChessBoardGeometry(0);

  bool get _animate => !MediaQuery.disableAnimationsOf(context);

  static int? _checkOf(ChessState state) => _rules.inCheck(state)
      ? state.board.indexOf(king | (state.whiteToMove ? 0 : black))
      : null;

  @override
  void didUpdateWidget(ChessBoard old) {
    super.didUpdateWidget(old);
    final changed = !identical(old.state, widget.state);
    if (changed || old.flipped != widget.flipped || !widget.enabled) {
      _clear();
    }
    if (!changed) return;
    _moves = ChessMoves.of(widget.state);
    _check = _checkOf(widget.state);
    final handed = _handed;
    _handed = null;
    final move = widget.lastMove;
    final slide = move == null
        ? null
        : MoveSlide.of(old.state, widget.state, move);
    _slide.stop();
    _sliding = null;
    if (slide == null || !_animate) return;
    if (handed != null && handed.move == move && !handed.fromItsSquare) return;
    _sliding = slide.liftedFrom(handed?.move == move ? 1 : 0);
    unawaited(_slide.forward(from: 0));
  }

  @override
  void dispose() {
    _hold.dispose();
    _shake.dispose();
    _slide.dispose();
    _held.dispose();
    super.dispose();
  }

  /// Drops the selection, the held piece, a drag and an open promotion card, without
  /// animating: the position or the board's turn changed under them.
  void _clear() {
    _run++;
    _hold.stop();
    _selected = null;
    _dragging = false;
    _held.value = null;
    if (_promotion != null) {
      _promotion = null;
      // This runs during a build, where a portal can't be hidden; until then it shows nothing.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _promotion == null) _portal.hide();
      });
    }
  }

  void _slideStatus(AnimationStatus status) {
    if (status.isCompleted && mounted) setState(() => _sliding = null);
  }

  /// Sets the held piece; the board below repaints only when its square changes.
  void _setHeld(_Held? held) {
    if (held?.square != _held.value?.square) {
      setState(() => _held.value = held);
    } else {
      _held.value = held;
    }
  }

  void _holdStep() {
    final (from, to) = (_from, _to);
    if (from == null || to == null) return;
    final t = Curves.ease.transform(_hold.value);
    _held.value = (
      square: to.square,
      offset: Offset.lerp(from.offset, to.offset, t)!,
      lift: from.lift + (to.lift - from.lift) * t,
    );
  }

  /// Moves the held piece to [offset] from its square, lifted [lift], in [duration] (at once
  /// with reduced motion), then runs [then].
  void _animateHeld({
    required Offset offset,
    required double lift,
    required Duration duration,
    VoidCallback? then,
  }) {
    final held = _held.value;
    final run = ++_run;
    if (held == null) {
      then?.call();
      return;
    }
    final to = (square: held.square, offset: offset, lift: lift);
    if (!_animate) {
      _hold.stop();
      _held.value = to;
      then?.call();
      return;
    }
    _from = held;
    _to = to;
    _hold.duration = duration;
    unawaited(
      _hold.forward(from: 0).then((_) {
        if (mounted && run == _run) then?.call();
      }),
    );
  }

  /// Picks up the piece on [square]: it rises, and its dots show (sheet §9).
  void _select(int square, {bool lift = true}) {
    setState(() => _selected = square);
    if (_held.value?.square != square) {
      _run++;
      _hold.stop();
      _setHeld((square: square, offset: Offset.zero, lift: 0));
    }
    if (lift) {
      _animateHeld(offset: Offset.zero, lift: 1, duration: liftDuration);
    } else {
      _run++;
      _hold.stop();
      _held.value = (square: square, offset: _held.value!.offset, lift: 1);
    }
  }

  /// Puts the selected piece down, sliding it home first if a finger or the promotion card
  /// moved it.
  void _deselect() {
    setState(() => _selected = null);
    final moved = _held.value?.offset != Offset.zero;
    _animateHeld(
      offset: Offset.zero,
      lift: 0,
      duration: moved ? slideDuration : liftDuration,
      then: () {
        if (_selected == null) _setHeld(null);
      },
    );
  }

  void _refuse(int square) {
    widget.onCant?.call(square);
    if (!_animate) return;
    setState(() => _shaken = square);
    unawaited(_shake.forward(from: 0));
  }

  /// Hands [move] over; [fromItsSquare] when the piece still stood on its square.
  void _hand(ChessMove move, {required bool fromItsSquare}) {
    setState(_clear);
    _handed = (move: move, fromItsSquare: fromItsSquare);
    widget.onMove(move);
  }

  /// What a tap or a drop decided.
  void _apply(ChessTap tap, {required bool dropped}) {
    if (tap.move case final move?) {
      _hand(move, fromItsSquare: !dropped);
    } else if (tap.promotion case final promotion?) {
      _openPromotion(promotion.from, promotion.to);
    } else if (tap.refused case final square?) {
      if (dropped) {
        widget.onCant?.call(square);
      } else {
        _refuse(square);
      }
      if (_selected != null || _held.value != null) _deselect();
    } else if (tap.selected case final square?) {
      if (dropped) {
        // Let go on its own square: it slides back there and stays up, selected.
        setState(() => _selected = square);
        _animateHeld(offset: Offset.zero, lift: 1, duration: slideDuration);
      } else if (square != _selected) {
        _select(square);
      }
    } else if (_selected != null) {
      _deselect();
    }
  }

  void _tap(int? square) {
    if (!widget.enabled || _promotion != null || _dragging) return;
    _apply(tapSquare(_moves, _selected, square), dropped: false);
  }

  void _dragStart(DragStartDetails details) {
    _dragging = false;
    if (!widget.enabled || _promotion != null) return;
    if (_inGestureZone(details.globalPosition)) return;
    final square = _geometry.squareAt(details.localPosition);
    if (square == null) return;
    // A finger that slips on a dot or ring still means it.
    final selected = _selected;
    if (selected != null && _moves.targets(selected).contains(square)) {
      _apply(tapSquare(_moves, selected, square), dropped: false);
      return;
    }
    final pick = pickUp(_moves, square);
    if (pick.selected == null) {
      _apply(pick, dropped: false);
      return;
    }
    _select(square, lift: false);
    _dragging = true;
  }

  void _dragUpdate(DragUpdateDetails details) {
    final held = _held.value;
    if (!_dragging || held == null) return;
    _held.value = (
      square: held.square,
      offset: held.offset + details.delta,
      lift: held.lift,
    );
  }

  void _dragEnd() {
    final held = _held.value;
    if (!_dragging || held == null) return;
    _dragging = false;
    // The square under the piece's middle, as it is seen, not where the finger holds it.
    final over = _geometry.squareAt(
      _geometry.squareRect(held.square).center + held.offset,
    );
    _apply(dropPiece(_moves, held.square, over), dropped: true);
  }

  /// Whether [at] (global) lies in the system's gesture zones at the screen's sides: a drag
  /// starting there belongs to the system (docs/ARCHITECTURE.md §8), as in Solitaire.
  bool _inGestureZone(Offset at) {
    final insets = MediaQuery.systemGestureInsetsOf(context);
    final width = MediaQuery.sizeOf(context).width;
    return at.dx < insets.left || at.dx > width - insets.right;
  }

  /// The pawn on [from] goes over [to] and the card asks what it becomes (sheet §9, C7).
  void _openPromotion(int from, int to) {
    setState(() => _promotion = (from: from, to: to));
    _portal.show();
    if (_held.value?.square != from) {
      _setHeld((square: from, offset: Offset.zero, lift: 1));
    }
    final g = _geometry;
    _animateHeld(
      offset: g.squareRect(to).topLeft - g.squareRect(from).topLeft,
      lift: 1,
      duration: slideDuration,
    );
  }

  void _promote(int promotion) {
    final pending = _promotion;
    if (pending == null) return;
    final move = _moves.move(pending.from, pending.to, promotion: promotion);
    if (move != null) _hand(move, fromItsSquare: false);
  }

  /// A tap outside the card, or the system's back: the pawn goes home and nothing is played.
  void _cancelPromotion() {
    if (_promotion == null) return;
    setState(() => _promotion = null);
    _portal.hide();
    _deselect();
  }

  /// The pieces above the board: a move sliding in, and the held piece.
  List<FloatingPiece> _floating() {
    final g = _geometry;
    final board = widget.state.board;
    final held = _held.value;
    return [
      if (_sliding case final slide?)
        for (final leg in slide.legs)
          leg.at(g, Curves.easeOut.transform(_slide.value)),
      if (held != null)
        (
          piece: board[held.square],
          rect: g.squareRect(held.square).shift(held.offset),
          lift: held.lift,
        ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final colors = ChessColors.of(context);
    final l10n = AppLocalizations.of(context);
    return LayoutBuilder(
      builder: (context, constraints) {
        final g = _geometry = ChessBoardGeometry(
          constraints.biggest.shortestSide,
          flipped: widget.flipped,
        );
        final selected = _selected;
        final slide = _sliding;
        return PopScope(
          canPop: _promotion == null,
          // The system's back closes the card first, like a tap outside it.
          onPopInvokedWithResult: (didPop, _) {
            if (!didPop) _cancelPromotion();
          },
          child: OverlayPortal(
            controller: _portal,
            overlayChildBuilder: (context) => switch (_promotion) {
              final promotion? => ChessPromotionOverlay(
                link: _link,
                board: g.size,
                square: g.squareRect(promotion.to),
                white: widget.state.board[promotion.from] & black == 0,
                onPick: _promote,
                onCancel: _cancelPromotion,
              ),
              null => const SizedBox.shrink(),
            },
            child: CompositedTransformTarget(
              link: _link,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                // The squares speak for themselves through the painter.
                excludeFromSemantics: true,
                // Picks the square the finger went down on, not where it was once it moved.
                dragStartBehavior: DragStartBehavior.down,
                onTapUp: (details) => _tap(g.squareAt(details.localPosition)),
                onPanStart: _dragStart,
                onPanUpdate: _dragUpdate,
                onPanEnd: (_) => _dragEnd(),
                child: SizedBox.square(
                  dimension: g.size,
                  child: Stack(
                    clipBehavior: Clip.none,
                    children: [
                      // Their own layers: a drag or a slide repaints only the pieces above.
                      RepaintBoundary(
                        child: CustomPaint(
                          size: Size.square(g.size),
                          painter: ChessBoardPainter(
                            state: widget.state,
                            geometry: g,
                            colors: colors,
                            l10n: l10n,
                            textDirection: Directionality.of(context),
                            onTap: widget.enabled && _promotion == null
                                ? _tap
                                : null,
                            lastMove: widget.lastMove,
                            selected: selected,
                            targets: selected == null || _promotion != null
                                ? const {}
                                : _moves.targets(selected),
                            check: _check,
                            hidden: {?_held.value?.square, ...?slide?.hidden},
                            shaken: _shaken,
                            shake: _shake,
                            fading: slide?.captured,
                            fade: slide?.captured == null ? null : _slide,
                          ),
                        ),
                      ),
                      RepaintBoundary(
                        child: CustomPaint(
                          size: Size.square(g.size),
                          painter: ChessFloatingPainter(
                            pieces: _floating,
                            geometry: g,
                            colors: colors,
                            repaint: _floatRepaint,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
