import 'dart:collection';

import 'package:flutter/foundation.dart' show listEquals;
import 'package:material_ui/material_ui.dart';
import 'package:plainsimplegames_core/games/klondike/cards.dart';
import 'package:plainsimplegames_core/games/klondike/state.dart';

import '../../l10n/app_localizations.dart';
import '../../retro/card_back.dart';
import '../../retro/card_drawings.dart';
import '../../retro/card_face.dart';
import '../../retro/colors.dart';
import '../../retro/slot.dart';
import 'card_names.dart';
import 'input.dart';
import 'layout.dart';
import 'motion.dart';

/// The table: every pile's slot and one widget per card, keyed by the card and placed by
/// [layout] (ARCHITECTURE.md §8), moving as [motion] says.
///
/// Taps reach [onCardTap] with the card, or [onStockTap], only from the cards and the slot
/// [isTappable] and [isEmptyStockTappable] allow in the state the cards are moving to; every
/// other card has no handler at all.
class KlondikeBoard extends StatefulWidget {
  const KlondikeBoard({
    super.key,
    required this.motion,
    required this.onCardTap,
    required this.onStockTap,
    this.top = 0,
    this.bottom = bottomReserve,
  });

  final BoardMotion motion;
  final ValueChanged<int> onCardTap;
  final VoidCallback onStockTap;

  /// The heights at the board's top and bottom kept free, upright, for the screen's title bar
  /// and its chips (see [layout]).
  final double top;
  final double bottom;

  @override
  State<KlondikeBoard> createState() => _KlondikeBoardState();
}

class _KlondikeBoardState extends State<KlondikeBoard> {
  /// The layouts of the states on screen (a step's two ends), so a frame only interpolates.
  final _layouts = HashMap<KlondikeState, KlondikeLayout>.identity();
  Size _layoutSize = Size.zero;
  (double, double) _layoutRoom = (0, 0);

  /// The painters of every card face, the back and every slot, built once per token set and
  /// language rather than on every frame (ARCHITECTURE.md §9, Painting).
  _Painters? _painters;

  _Painters _paintersFor(RetroColors colors, List<String> letters) {
    final cached = _painters;
    if (cached != null &&
        identical(cached.colors, colors) &&
        listEquals(cached.letters, letters)) {
      return cached;
    }
    SlotPainter slot(SlotMark mark) => SlotPainter(colors: colors, mark: mark);
    return _painters = (
      colors: colors,
      letters: letters,
      faces: [
        for (var card = 0; card < 52; card++)
          CardFacePainter(
            rank: rankOf(card),
            suit: suitOf(card),
            rankLabel: letters[rankOf(card)],
            colors: colors,
          ),
      ],
      back: CardBackPainter(colors: colors),
      // The marks of look.md §8.2: the foundations show their suits in pile order ♣ ♦ ♥ ♠, the
      // columns the king, the only card that may go there.
      slots: [
        slot(SlotMark.recycle),
        slot(SlotMark.ring),
        for (final suit in suitPaths) slot(SlotMark.shape(suit)),
        for (var c = 0; c < columnCount; c++)
          slot(SlotMark.letter(letters.last)),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    // Looked up once here rather than on every animation frame.
    final words = (
      names: cardNames(l10n),
      faceDown: l10n.klondikeFaceDown,
      slots: slotNames(l10n),
    );
    final painters = _paintersFor(RetroColors.of(context), rankLetters(l10n));
    return LayoutBuilder(
      builder: (context, constraints) => ListenableBuilder(
        listenable: widget.motion.frames,
        builder: (context, _) => _table(constraints.biggest, painters, words),
      ),
    );
  }

  KlondikeLayout _layoutOf(KlondikeState state, Size size) {
    final room = (widget.top, widget.bottom);
    if (size != _layoutSize || room != _layoutRoom) {
      _layouts.clear();
      _layoutSize = size;
      _layoutRoom = room;
    }
    return _layouts[state] ??= layout(
      state,
      size,
      top: widget.top,
      bottom: widget.bottom,
    );
  }

  Widget _table(Size size, _Painters painters, _Words words) {
    final motion = widget.motion;
    final state = motion.to;
    final to = _layoutOf(state, size);
    final from = _layoutOf(motion.from, size);
    _layouts.removeWhere(
      (s, _) => !identical(s, state) && !identical(s, motion.from),
    );
    final t = motion.progress;
    final width = to.cardSize.width;

    // Cards on the move are painted above the others, each group bottom → top in its pile.
    final cards =
        [
          for (final MapEntry(key: card, value: place) in to.cards.entries)
            (
              card: card,
              place: place,
              moving: from.cards[card]?.rect != place.rect,
            ),
        ]..sort((a, b) {
          if (a.moving != b.moving) return a.moving ? 1 : -1;
          return a.place.order.compareTo(b.place.order);
        });

    return Stack(
      children: [
        for (var pile = 0; pile < pileCount; pile++)
          Positioned.fromRect(
            rect: to.slots[pile],
            child: _slot(pile, state, painters, words),
          ),
        for (final (:card, :place, moving: _) in cards)
          Positioned.fromRect(
            key: ValueKey(card),
            rect: Rect.lerp(
              from.cards[card]?.rect ?? place.rect,
              place.rect,
              t,
            )!.shift(Offset(motion.shakeOffset(card) * width, 0)),
            child: _CardView(
              label: _label(card, place, state, to, words),
              onTap: isTappable(state, place.pile, place.order)
                  ? (place.pile == stockPile
                        ? widget.onStockTap
                        : () => widget.onCardTap(card))
                  : null,
              painter: place.faceUp ? painters.faces[card] : painters.back,
            ),
          ),
      ],
    );
  }

  /// An empty place: named for screen readers while nothing lies on it, and the empty stock
  /// takes a tap when that turns the waste back over.
  Widget _slot(
    int pile,
    KlondikeState state,
    _Painters painters,
    _Words words,
  ) => _CardView.slot(
    label: state.piles[pile].isEmpty ? words.slots[pile] : null,
    onTap: pile == stockPile && isEmptyStockTappable(state)
        ? widget.onStockTap
        : null,
    child: CustomPaint(painter: painters.slots[pile]),
  );

  /// What a screen reader says for [card], or null for a card hidden right under the next one
  /// of its pile (the stock, the waste below its fan, a foundation), which nobody can see.
  String? _label(
    int card,
    CardPlacement place,
    KlondikeState state,
    KlondikeLayout layout,
    _Words words,
  ) {
    final pile = state.piles[place.pile];
    // Outside the columns the next card lies straight on top, at most risen a point or two.
    if (!isColumn(place.pile) &&
        place.order < pile.length - 1 &&
        layout.cards[pile[place.order + 1]]!.rect.left == place.rect.left) {
      return null;
    }
    if (place.pile == stockPile) return words.slots[stockPile];
    return place.faceUp ? words.names[card] : words.faceDown;
  }
}

/// The board's words in the player's language, from the ARB files.
typedef _Words = ({List<String> names, String faceDown, List<String> slots});

/// What [_KlondikeBoardState._paintersFor] keeps, with the tokens and letters it was built for.
typedef _Painters = ({
  RetroColors colors,
  List<String> letters,
  List<CardFacePainter> faces,
  CardBackPainter back,
  List<SlotPainter> slots,
});

/// One card (or a slot): its picture, its screen-reader label, and a tap handler only when a
/// tap may do something.
class _CardView extends StatelessWidget {
  _CardView({
    required this.label,
    required this.onTap,
    required CustomPainter painter,
  }) : child = RepaintBoundary(child: CustomPaint(painter: painter));

  const _CardView.slot({
    required this.label,
    required this.onTap,
    required this.child,
  });

  /// Null for a card nobody can see: it is left out of the semantics tree.
  final String? label;
  final VoidCallback? onTap;
  final Widget child;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    excluding: label == null,
    child: Semantics(
      container: label != null,
      label: label,
      child: GestureDetector(
        // Opaque, so a tap on a card never reaches the card below it.
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: child,
      ),
    ),
  );
}
