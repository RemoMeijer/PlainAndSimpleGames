import 'dart:collection';

import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';
import 'package:plainsimplegames_core/games/klondike/cards.dart';
import 'package:plainsimplegames_core/games/klondike/state.dart';

import '../../l10n/app_localizations.dart';
import '../../retro/card_back.dart';
import '../../retro/card_drawings.dart';
import '../../retro/card_face.dart';
import '../../retro/colors.dart';
import '../../retro/slot.dart';
import '../../session/screen_space.dart';
import 'card_motion.dart';
import 'card_names.dart';
import 'cascade.dart';
import 'drag.dart';
import 'input.dart';
import 'layout.dart';
import 'motion.dart';

/// The table: every pile's slot and one widget per card, keyed by the card and placed by
/// [layout] (docs/ARCHITECTURE.md §8), moving as [motion] says.
///
/// Taps reach [onCardTap] with the card, or [onStockTap], only from the cards and the slot
/// [isTappable] and [isEmptyStockTappable] allow, in the step on screen or where the group
/// ends (the controller's state, which every input acts on); every other card has no handler
/// at all. The cards [isDraggable] allows there can be dragged, and their drop reaches
/// [onCardDrop] (sheet §7).
class KlondikeBoard extends StatefulWidget {
  const KlondikeBoard({
    super.key,
    required this.motion,
    required this.onCardTap,
    required this.onStockTap,
    required this.onCardDrop,
    required this.deck,
    this.top = 0,
    this.bottom = bottomReserve,
    this.rail = railWidth,
    this.cascade,
  });

  final BoardMotion motion;
  final ValueChanged<int> onCardTap;
  final VoidCallback onStockTap;
  final ValueChanged<CardDrop> onCardDrop;

  /// The side the stock and the waste lie on (see [layout]). A change moves them at once.
  final DeckSide deck;

  /// The heights at the board's top and bottom kept free, upright, for the screen's title bar
  /// and its chips (see [layout]).
  final double top;
  final double bottom;

  /// Sideways, the width of the rail at each edge for the chips (see [layout]).
  final double rail;

  /// The win's cascade, flying over the table: the cards it has taken off aren't drawn.
  final Cascade? cascade;

  @override
  State<KlondikeBoard> createState() => _KlondikeBoardState();
}

class _KlondikeBoardState extends State<KlondikeBoard> {
  /// The layouts of the states on screen (a step's two ends), so a frame only interpolates.
  final _layouts = HashMap<KlondikeState, KlondikeLayout>.identity();
  Size _layoutSize = Size.zero;

  /// What the layouts in [_layouts] were made for besides the size: the deck's side and the
  /// room kept at the top, bottom and in the rails. A change of any of them clears them.
  (DeckSide, double, double, double)? _layoutFor;

  /// Every card's legs through the group on screen, and what they were worked out for.
  Map<int, List<Leg>> _legs = const {};
  Object? _legsFor;

  /// The painters of every card face, the back and every slot, built once per token set and
  /// language rather than on every frame (docs/ARCHITECTURE.md §9, Painting).
  _Painters? _painters;

  _Painters _paintersFor(RetroColors colors, List<String> letters) {
    final cached = _painters;
    if (cached != null &&
        identical(cached.colors, colors) &&
        listEquals(cached.letters, letters)) {
      return cached;
    }
    SlotPainter slot(SlotMark mark) => SlotPainter(colors: colors, mark: mark);
    List<CardFacePainter> faces({required bool shadow}) => [
      for (var card = 0; card < 52; card++)
        CardFacePainter(
          rank: rankOf(card),
          suit: suitOf(card),
          rankLabel: letters[rankOf(card)],
          colors: colors,
          shadow: shadow,
        ),
    ];
    return _painters = (
      colors: colors,
      letters: letters,
      faces: faces(shadow: true),
      flatFaces: faces(shadow: false),
      back: CardBackPainter(colors: colors),
      flatBack: CardBackPainter(colors: colors, shadow: false),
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

  /// The drag a finger is making, if any; its cards are drawn held up while [_held] is set.
  CardDrag? _drag;

  /// The cards held up on the board as shown: none once something else has changed it.
  CardDrag? get _held => switch (_drag) {
    final drag? when identical(drag.state, widget.motion.states.last) => drag,
    _ => null,
  };

  /// Whether [card] is held up: it is drawn above every other card.
  bool _isHeld(int card) => _held?.cards.contains(card) ?? false;

  /// How [card], at [place] on a board where a sheet point is [point], is drawn while it is
  /// held up; null when it isn't.
  CardPose? _heldPoseOf(int card, CardPlacement place, double point) =>
      _isHeld(card) ? heldPose(place, _held!.offset, point) : null;

  /// Picks up [card] and the cards on top of it as a finger at [at] (global) starts to drag
  /// it, or returns null when the drag is not for the cards: one is already held, the deal
  /// plays, it starts in the system's gesture zones, or [card] may not be picked up.
  ///
  /// Like a tap, a drag acts on the board the controller holds, which is where the group on
  /// screen ends: any group still playing is shown at its end first.
  Drag? _startDrag(int card, Offset at) {
    final motion = widget.motion;
    // Not [_drag]: a held card's recognizer that goes away with its handler (another finger
    // covered it) never ends its drag.
    if (_held != null || motion.isDealing) return null;
    if (inGestureZone(context, at)) return null;
    final state = motion.states.last;
    motion.show(state);
    final from = locate(state, card);
    if (from == null || !isDraggable(state, from.pile, from.index)) return null;
    final drag = CardDrag(
      state,
      from.pile,
      from.index,
      _toBoard,
      _moved,
      _drop,
    );
    setState(() => _drag = drag);
    return drag;
  }

  /// A movement in global points as one in the board's: the difference of two positions.
  Offset _toBoard(Offset movement) {
    final box = context.findRenderObject()! as RenderBox;
    return box.globalToLocal(movement) - box.globalToLocal(Offset.zero);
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
    final layout = _layoutOf(state, _layoutSize);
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
    final made = (widget.deck, widget.top, widget.bottom, widget.rail);
    if (size != _layoutSize || made != _layoutFor) {
      _layouts.clear();
      _layoutSize = size;
      _layoutFor = made;
    }
    return _layouts[state] ??= layout(
      state,
      size,
      deck: widget.deck,
      top: widget.top,
      bottom: widget.bottom,
      rail: widget.rail,
    );
  }

  /// Works out where every card goes in each step of the group on screen, once per group and
  /// size, so a frame only looks its legs up.
  Map<int, List<Leg>> _legsOf(Size size) {
    final motion = widget.motion;
    final states = motion.states;
    final key = (
      states,
      motion.dropped,
      size,
      widget.deck,
      widget.top,
      widget.bottom,
      widget.rail,
    );
    if (key == _legsFor) return _legs;
    _layouts.removeWhere((s, _) => !states.any((k) => identical(k, s)));
    final legs = <int, List<Leg>>{};
    for (var i = 1; i < states.length; i++) {
      final from = _layoutOf(states[i - 1], size);
      final point = from.cardSize.width / 48;
      for (final MapEntry(key: card, value: place) in _layoutOf(
        states[i],
        size,
      ).cards.entries) {
        var (was, style) = (from.cards[card]!, motion.styles[i]);
        // Cards let go after a drag set off from where they were dropped.
        if (i == 1 && motion.dropped.containsKey(card)) {
          (was, style) = (was.at(motion.dropped[card]!), LegStyle.drop);
        }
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
    final end = motion.states.last;
    final last = _layoutOf(end, size);
    // Whether [card], at [place] in the step on screen, may take [input] there or at the end.
    bool either(
      bool Function(KlondikeState, int, int) input,
      int card,
      CardPlacement place,
    ) {
      final at = last.cards[card]!;
      return input(end, at.pile, at.order) ||
          input(state, place.pile, place.order);
    }

    // Cards on the move are painted above the others (§10.1), held ones above all, each pile
    // bottom → top.
    final cards =
        [
          for (final MapEntry(key: card, value: place) in to.cards.entries)
            if (!hidden.contains(card))
              (
                card: card,
                place: place,
                pose:
                    _heldPoseOf(card, place, point) ??
                    switch (legs[card]) {
                      final legs? => cardPose(legs, time, point),
                      null => restingPose(place),
                    },
              ),
        ]..sort((a, b) {
          final (heldA, heldB) = (_isHeld(a.card), _isHeld(b.card));
          if (heldA != heldB) return heldA ? 1 : -1;
          if (a.pose.moving != b.pose.moving) return a.pose.moving ? 1 : -1;
          return a.pose.order.compareTo(b.pose.order);
        });

    // Outside the columns a pile's cards lie straight on top of each other (§8.4). A card at
    // rest under the next one at rest on the same rect can't be seen, so it isn't built, and a
    // card lying on another casts no shadow: a pile shows its height by rising, not by stacked
    // shadows (§4.2). Slots under a card at rest aren't painted either.
    final poses = {for (final c in cards) c.card: c.pose};
    // A shaking card still lies on its pile, but may show the card under it.
    bool lying(int card) => switch (poses[card]) {
      final pose? => !pose.moving && pose.rect == to.cards[card]!.rect,
      null => false,
    };
    bool resting(int card) => lying(card) && motion.shakeOffset(card) == 0;
    bool covered(int card, CardPlacement place) {
      final pile = state.piles[place.pile];
      if (isColumn(place.pile) || place.order + 1 >= pile.length) return false;
      final next = pile[place.order + 1];
      return resting(card) &&
          resting(next) &&
          poses[next]!.rect == poses[card]!.rect;
    }

    // On a lower level of its pile: the pile's bottom card lies under it, a point or more down.
    bool onAnother(int card, CardPlacement place) {
      if (isColumn(place.pile) || place.order == 0) return false;
      final bottom = state.piles[place.pile].first;
      return lying(card) &&
          lying(bottom) &&
          poses[bottom]!.rect.left == poses[card]!.rect.left &&
          poses[bottom]!.rect != poses[card]!.rect;
    }

    final restingRects = {
      for (final c in cards)
        if (resting(c.card)) c.pose.rect,
    };

    return Stack(
      children: [
        for (var pile = 0; pile < pileCount; pile++)
          Positioned.fromRect(
            rect: to.slots[pile],
            child: _slot(
              pile,
              state,
              end,
              painters,
              words,
              covered: restingRects.contains(to.slots[pile]),
            ),
          ),
        for (final (:card, :place, :pose) in cards)
          if (!covered(card, place))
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
                  onTap: !either(isTappable, card, place)
                      ? null
                      : last.cards[card]!.pile == stockPile
                      ? widget.onStockTap
                      : () => widget.onCardTap(card),
                  onDrag: either(isDraggable, card, place)
                      ? (at) => _startDrag(card, at)
                      : null,
                  painter: _painterOf(
                    card,
                    pose,
                    painters,
                    shadow: !onAnother(card, place),
                  ),
                ),
              ),
            ),
      ],
    );
  }

  /// The cached painter of [card]'s side up, with or without its resting [shadow], or while it
  /// is lifted one with its lifted shadow.
  CustomPainter _painterOf(
    int card,
    CardPose pose,
    _Painters painters, {
    required bool shadow,
  }) {
    if (pose.lift == 0) {
      return switch ((pose.faceUp, shadow)) {
        (true, true) => painters.faces[card],
        (true, false) => painters.flatFaces[card],
        (false, true) => painters.back,
        (false, false) => painters.flatBack,
      };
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
  /// takes a tap when that turns the waste back over, in the step on screen or at the end.
  /// Unpainted while it is [covered] by a card at rest.
  Widget _slot(
    int pile,
    KlondikeState state,
    KlondikeState end,
    _Painters painters,
    _Words words, {
    required bool covered,
  }) => _CardView.slot(
    label: state.piles[pile].isEmpty ? words.slots[pile] : null,
    onTap:
        pile == stockPile &&
            (isEmptyStockTappable(state) || isEmptyStockTappable(end))
        ? widget.onStockTap
        : null,
    child: CustomPaint(painter: covered ? null : painters.slots[pile]),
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
  List<CardFacePainter> flatFaces,
  CardBackPainter back,
  CardBackPainter flatBack,
  List<SlotPainter> slots,
});

/// One card (or a slot): its picture, its screen-reader label, and a tap handler only when a
/// tap may do something.
class _CardView extends StatelessWidget {
  _CardView({
    required this.label,
    required this.onTap,
    required this.onDrag,
    required CustomPainter painter,
  }) : child = RepaintBoundary(child: CustomPaint(painter: painter));

  const _CardView.slot({
    required this.label,
    required this.onTap,
    required this.child,
  }) : onDrag = null;

  /// Null for a card nobody can see: it is left out of the semantics tree.
  final String? label;
  final VoidCallback? onTap;

  /// Starts a drag once the finger has moved past the touch slop, where a tap no longer
  /// counts. A pointer-only convenience: screen readers keep the tap.
  final GestureMultiDragStartCallback? onDrag;
  final Widget child;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    excluding: label == null,
    child: Semantics(
      container: label != null,
      label: label,
      child: RawGestureDetector(
        excludeFromSemantics: true,
        gestures: {
          if (onDrag case final onDrag?)
            ImmediateMultiDragGestureRecognizer:
                GestureRecognizerFactoryWithHandlers<
                  ImmediateMultiDragGestureRecognizer
                >(
                  ImmediateMultiDragGestureRecognizer.new,
                  (recognizer) => recognizer.onStart = onDrag,
                ),
        },
        child: GestureDetector(
          // Opaque, so a tap on a card never reaches the card below it.
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: child,
        ),
      ),
    ),
  );
}
