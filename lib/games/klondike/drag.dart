import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';
import 'package:plainsimplegames_core/games/klondike/state.dart';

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
/// wide, by [insets]: a drag starting there belongs to the system (docs/ARCHITECTURE.md §8).
bool inGestureZone(Offset at, double width, EdgeInsets insets) =>
    at.dx < insets.left || at.dx > width - insets.right;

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
