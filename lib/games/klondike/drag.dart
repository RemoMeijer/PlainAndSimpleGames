import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';
import 'package:plainsimplegames_core/games/klondike/state.dart';

import 'board.dart';
import 'card_motion.dart';
import 'input.dart';
import 'layout.dart';

/// Where a drag was let go (docs/games/klondike.md §7): card [index] of [pile] with every card
/// on top of it, over pile [to] (null: over none; [pile] too when the system cancelled the
/// drag). [rects] holds where each of those cards lay on the board, unlifted, when let go.
typedef CardDrop = ({int pile, int index, int? to, Map<int, Rect> rects});

/// The pile that cards let go with the picked-up one at [grabbed] are dropped on, on the board
/// [layout] lays out for [state]: the one whose place overlaps [grabbed] most, ties to the lower
/// pile number; null when it overlaps none. A pile's place is its slot and every card on it, so
/// a column takes a drop anywhere along its cards.
int? dropTarget(KlondikeLayout layout, KlondikeState state, Rect grabbed) {
  int? best;
  var most = 0.0;
  for (var pile = 0; pile < pileCount; pile++) {
    var place = layout.slots[pile];
    for (final card in state.piles[pile]) {
      place = place.expandToInclude(layout.cards[card]!.rect);
    }
    final overlap = place.intersect(grabbed);
    if (overlap.width <= 0 || overlap.height <= 0) continue;
    final area = overlap.width * overlap.height;
    if (area > most) (most, best) = (area, pile);
  }
  return best;
}

/// Whether [at] lies in the system's gesture zones at the left and right of a screen [width]
/// wide, by [insets]: a drag starting there belongs to the system (ARCHITECTURE.md §8).
bool inGestureZone(Offset at, double width, EdgeInsets insets) =>
    at.dx < insets.left || at.dx > width - insets.right;

extension DroppedPlacement on CardPlacement {
  /// This card let go at [rect] after a drag.
  CardPlacement at(Rect rect) =>
      CardPlacement(rect: rect, faceUp: faceUp, pile: pile, order: order);
}

/// Cards a finger holds up (sheet §7): card [index] of [pile] in [state] and every card on top
/// of it, moved [offset] so far. A [Drag] the card's gesture recognizer moves.
final class CardDrag implements Drag {
  CardDrag(this.state, this.pile, this.index, this._onMove, this._onEnd)
    : cards = state.piles[pile].sublist(index);

  /// The board the cards were picked up from.
  final KlondikeState state;
  final int pile, index;

  /// The held cards, the picked-up one first.
  final List<int> cards;

  final VoidCallback _onMove;
  final ValueChanged<CardDrag> _onEnd;

  Offset get offset => _offset;
  Offset _offset = Offset.zero;

  /// Whether the system took the pointer rather than the finger letting go.
  bool get cancelled => _cancelled;
  bool _cancelled = false;

  @override
  void update(DragUpdateDetails details) {
    _offset += details.delta;
    _onMove();
  }

  @override
  void end(DragEndDetails details) => _onEnd(this);

  /// The system took the pointer: the cards go back as when let go over their own pile.
  @override
  void cancel() {
    _cancelled = true;
    _onEnd(this);
  }
}

/// The board's part in a drag: picking cards up, and handing their drop to
/// [KlondikeBoard.onCardDrop]. [layoutNow] lays a state out on the board as it is shown.
mixin BoardDragging on State<KlondikeBoard> {
  KlondikeLayout layoutNow(KlondikeState state);

  CardDrag? _drag;

  /// The cards held up on the board as shown: none once something else has changed it.
  CardDrag? get _held => switch (_drag) {
    final drag? when identical(drag.state, widget.motion.states.last) => drag,
    _ => null,
  };

  /// Whether [card] is held up: it is drawn above every other card.
  bool isHeld(int card) => _held?.cards.contains(card) ?? false;

  /// How [card], at [place] on a board where a sheet point is [point], is drawn while it is
  /// held up; null when it isn't.
  CardPose? heldPoseOf(int card, CardPlacement place, double point) =>
      isHeld(card) ? heldPose(place, _held!.offset, point) : null;

  /// Picks up [card] and the cards on top of it as a finger at [at] (global) starts to drag
  /// it, or returns null when the drag is not for the cards: one is already held, the deal
  /// plays, it starts in the system's gesture zones, or [card] may not be picked up.
  ///
  /// Like a tap, a drag acts on the board the controller holds, which is where the group on
  /// screen ends: any group still playing is shown at its end first.
  Drag? startDrag(int card, Offset at) {
    final motion = widget.motion;
    // Not [_drag]: a held card's recognizer that goes away with its handler (another finger
    // covered it) never ends its drag.
    if (_held != null || motion.isDealing) return null;
    final width = MediaQuery.sizeOf(context).width;
    if (inGestureZone(at, width, MediaQuery.systemGestureInsetsOf(context))) {
      return null;
    }
    final state = motion.states.last;
    motion.show(state);
    final from = locate(state, card);
    if (from == null || !isDraggable(state, from.pile, from.index)) return null;
    final drag = CardDrag(state, from.pile, from.index, _moved, _drop);
    setState(() => _drag = drag);
    return drag;
  }

  void _moved() {
    if (mounted) setState(() {});
  }

  void _drop(CardDrag drag) {
    if (!mounted || !identical(drag, _drag)) return;
    setState(() => _drag = null);
    final state = widget.motion.states.last;
    // Another finger played something meanwhile: the held cards are already where it put them.
    if (!identical(state, drag.state)) return;
    final layout = layoutNow(state);
    final rects = {
      for (final card in drag.cards)
        card: layout.cards[card]!.rect.shift(drag.offset),
    };
    final to = drag.cancelled
        ? drag.pile
        : dropTarget(layout, state, rects[drag.cards.first]!);
    widget.onCardDrop((
      pile: drag.pile,
      index: drag.index,
      to: to,
      rects: rects,
    ));
  }
}
