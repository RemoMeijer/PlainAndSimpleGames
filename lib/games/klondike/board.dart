import 'dart:collection';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:plainsimplegames_core/games/klondike/cards.dart';
import 'package:plainsimplegames_core/games/klondike/state.dart';

import '../../l10n/app_localizations.dart';
import '../../retro/colors.dart';
import 'card_names.dart';
import 'card_painter.dart';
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
  });

  final BoardMotion motion;
  final ValueChanged<int> onCardTap;
  final VoidCallback onStockTap;

  @override
  State<KlondikeBoard> createState() => _KlondikeBoardState();
}

class _KlondikeBoardState extends State<KlondikeBoard> {
  final _text = IndexText();

  /// The layouts of the states on screen (a step's two ends), so a frame only interpolates.
  final _layouts = HashMap<KlondikeState, KlondikeLayout>.identity();
  Size _layoutSize = Size.zero;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    // Looked up once here rather than on every animation frame.
    final words = (
      letters: rankLetters(l10n),
      names: cardNames(l10n),
      faceDown: l10n.klondikeFaceDown,
      stock: l10n.klondikeStock,
    );
    final colors = cardColors(RetroColors.of(context));
    // The system's back-gesture zones stay free (ARCHITECTURE.md §8), and so does a display
    // cutout. Both are measured from the screen's edge, so the larger one counts.
    final gestures = MediaQuery.systemGestureInsetsOf(context);
    final padding = MediaQuery.paddingOf(context);
    return ColoredBox(
      color: colors.table,
      child: Padding(
        padding: EdgeInsets.only(
          left: math.max(gestures.left, padding.left),
          right: math.max(gestures.right, padding.right),
        ),
        child: LayoutBuilder(
          builder: (context, constraints) => ListenableBuilder(
            listenable: widget.motion.frames,
            builder: (context, _) => _table(constraints.biggest, colors, words),
          ),
        ),
      ),
    );
  }

  KlondikeLayout _layoutOf(KlondikeState state, Size size) {
    if (size != _layoutSize) {
      _layouts.clear();
      _layoutSize = size;
    }
    return _layouts[state] ??= layout(state, size);
  }

  Widget _table(Size size, CardColors colors, _Words words) {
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
            child: _slot(pile, state, colors, words),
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
              painter: CardPainter(
                card: card,
                faceUp: place.faceUp,
                rank: words.letters[rankOf(card)],
                colors: colors,
                text: _text,
              ),
            ),
          ),
      ],
    );
  }

  Widget _slot(int pile, KlondikeState state, CardColors colors, _Words words) {
    final paint = CustomPaint(
      painter: SlotPainter(
        colors: colors,
        suit: isFoundation(pile) ? pile - firstFoundationPile : null,
        ring: pile == stockPile,
      ),
    );
    if (pile != stockPile || state.piles[stockPile].isNotEmpty) return paint;
    return _CardView.slot(
      label: words.stock,
      onTap: isEmptyStockTappable(state) ? widget.onStockTap : null,
      child: paint,
    );
  }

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
    if (place.order < pile.length - 1 &&
        layout.cards[pile[place.order + 1]]!.rect == place.rect) {
      return null;
    }
    if (place.pile == stockPile) return words.stock;
    return place.faceUp ? words.names[card] : words.faceDown;
  }
}

/// The board's words in the player's language, from the ARB files.
typedef _Words = ({
  List<String> letters,
  List<String> names,
  String faceDown,
  String stock,
});

/// One card (or the empty stock's slot): its picture, its screen-reader label, and a tap
/// handler only when a tap may do something.
class _CardView extends StatelessWidget {
  _CardView({
    required this.label,
    required this.onTap,
    required CardPainter painter,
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
