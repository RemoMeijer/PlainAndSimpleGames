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
import 'card_motion.dart';
import 'card_names.dart';
import 'cascade.dart';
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
    this.cascade,
  });

  final BoardMotion motion;
  final ValueChanged<int> onCardTap;
  final VoidCallback onStockTap;

  /// The heights at the board's top and bottom kept free, upright, for the screen's title bar
  /// and its chips (see [layout]).
  final double top;
  final double bottom;

  /// The win's cascade, flying over the table: the cards it has taken off aren't drawn.
  final Cascade? cascade;

  @override
  State<KlondikeBoard> createState() => _KlondikeBoardState();
}

class _KlondikeBoardState extends State<KlondikeBoard> {
  /// The layouts of the states on screen (a step's two ends), so a frame only interpolates.
  final _layouts = HashMap<KlondikeState, KlondikeLayout>.identity();
  Size _layoutSize = Size.zero;
  (double, double) _layoutRoom = (0, 0);

  /// Every card's legs through the group on screen, and what they were worked out for.
  Map<int, List<Leg>> _legs = const {};
  Object? _legsFor;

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
    final board = LayoutBuilder(
      builder: (context, constraints) => ListenableBuilder(
        listenable: Listenable.merge([
          widget.motion.frames,
          ?widget.cascade?.hidden,
        ]),
        builder: (context, _) => _table(constraints.biggest, painters, words),
      ),
    );
    return switch (widget.cascade) {
      final cascade? => CustomPaint(
        foregroundPainter: CascadePainter(cascade),
        // The cascade repaints on every frame it plays; the cards below needn't.
        child: RepaintBoundary(child: board),
      ),
      null => board,
    };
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

  /// Works out where every card goes in each step of the group on screen, once per group and
  /// size, so a frame only looks its legs up.
  Map<int, List<Leg>> _legsOf(Size size) {
    final motion = widget.motion;
    final states = motion.states;
    final key = (states, size, widget.top, widget.bottom);
    if (key == _legsFor) return _legs;
    _layouts.removeWhere((s, _) => !states.any((k) => identical(k, s)));
    final legs = <int, List<Leg>>{};
    for (var i = 1; i < states.length; i++) {
      final from = _layoutOf(states[i - 1], size);
      final point = from.cardSize.width / 48;
      final style = motion.styles[i];
      for (final MapEntry(key: card, value: place) in _layoutOf(
        states[i],
        size,
      ).cards.entries) {
        final was = from.cards[card]!;
        if (was.rect == place.rect && was.faceUp == place.faceUp) continue;
        final delay = legDelay(
          style,
          states[i - 1],
          states[i],
          place.pile,
          place.order,
        );
        final leg = Leg(motion.starts[i] + delay, was, place, style);
        final earlier = legs[card] ??= [];
        earlier.add(earlier.isEmpty ? leg : leg.after(earlier.last, point));
      }
    }
    _legsFor = key;
    return _legs = legs;
  }

  Widget _table(Size size, _Painters painters, _Words words) {
    final motion = widget.motion;
    final state = motion.to;
    final to = _layoutOf(state, size);
    final legs = _legsOf(size);
    final time = motion.time;
    final point = to.cardSize.width / 48;
    final hidden = widget.cascade?.hidden.value ?? const {};

    // Cards on the move are painted above the others (§10.1), each pile bottom → top.
    final cards =
        [
          for (final MapEntry(key: card, value: place) in to.cards.entries)
            if (!hidden.contains(card))
              (
                card: card,
                place: place,
                pose: switch (legs[card]) {
                  final legs? => cardPose(legs, time, point),
                  null => restingPose(place),
                },
              ),
        ]..sort((a, b) {
          if (a.pose.moving != b.pose.moving) return a.pose.moving ? 1 : -1;
          return a.pose.order.compareTo(b.pose.order);
        });

    return Stack(
      children: [
        for (var pile = 0; pile < pileCount; pile++)
          Positioned.fromRect(
            rect: to.slots[pile],
            child: _slot(pile, state, painters, words),
          ),
        for (final (:card, :place, :pose) in cards)
          Positioned.fromRect(
            key: ValueKey(card),
            rect: pose.rect.translate(motion.shakeOffset(card) * point, 0),
            child: Transform(
              alignment: Alignment.center,
              transform: Matrix4.diagonal3Values(
                pose.scale * pose.flip,
                pose.scale,
                1,
              ),
              child: _CardView(
                label: _label(card, place, state, to, words),
                onTap: isTappable(state, place.pile, place.order)
                    ? (place.pile == stockPile
                          ? widget.onStockTap
                          : () => widget.onCardTap(card))
                    : null,
                painter: _painterOf(card, pose, painters),
              ),
            ),
          ),
      ],
    );
  }

  /// The cached painter of [card]'s side up, or while it is lifted one with its lifted shadow.
  CustomPainter _painterOf(int card, CardPose pose, _Painters painters) {
    if (pose.lift == 0) {
      return pose.faceUp ? painters.faces[card] : painters.back;
    }
    // Only for the few cards on the move, for the frames they move.
    if (!pose.faceUp) {
      return CardBackPainter(colors: painters.colors, lift: pose.lift);
    }
    final face = painters.faces[card];
    return CardFacePainter(
      rank: face.rank,
      suit: face.suit,
      rankLabel: face.rankLabel,
      colors: painters.colors,
      lift: pose.lift,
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
