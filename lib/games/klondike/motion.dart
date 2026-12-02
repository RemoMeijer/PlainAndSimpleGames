import 'dart:async';
import 'dart:collection';
import 'dart:math' as math;

import 'package:flutter/animation.dart';
import 'package:flutter/foundation.dart';
import 'package:plainsimplegames_core/games/klondike/state.dart';

/// How long one step of a group takes on screen: ARCHITECTURE.md §9 allows about 200 ms, and
/// the finish sends several cards up one after another and should still feel quick.
const stepDuration = Duration(milliseconds: 150);

/// How long a card shakes after a tap that has no legal move.
const shakeDuration = Duration(milliseconds: 200);

/// How far a shaking card swings to each side, as a fraction of the card width.
const shakeAmplitude = 0.08;

/// What the board shows and how its cards get there (ARCHITECTURE.md §8, "Animating a group").
///
/// Each card is drawn [progress] of the way from its place in [from] to its place in [to]. A
/// group's step states play one after another, each step from the one before; when the last
/// has arrived, [from] and [to] are the same state and no ticker runs (§9: nothing ticks while
/// the board is idle).
///
/// Notifies when a step begins or ends, which is when the status line and the win message may
/// change; [frames] also notifies on every animation frame, for the board itself.
final class BoardMotion extends ChangeNotifier {
  BoardMotion({required TickerProvider vsync, required KlondikeState shown})
    : _from = shown,
      _to = shown,
      _step = AnimationController(
        vsync: vsync,
        duration: stepDuration,
        value: 1,
      ),
      _shake = AnimationController(vsync: vsync, duration: shakeDuration) {
    _step.addStatusListener(_onStepStatus);
    _shake.addStatusListener(_onShakeStatus);
  }

  final AnimationController _step;
  final AnimationController _shake;

  /// The step states still to come after [to], in order.
  final Queue<KlondikeState> _pending = Queue();

  KlondikeState _from;
  KlondikeState _to;
  Set<int> _shaking = const {};

  /// Where the cards of the current step come from.
  KlondikeState get from => _from;

  /// Where the cards of the current step go: what the board shows once it is idle.
  KlondikeState get to => _to;

  /// How far the current step is, 0–1, eased.
  double get progress => Curves.easeOut.transform(_step.value);

  /// Whether a step is under way or still to come.
  bool get isMoving => _step.isAnimating || _pending.isNotEmpty;

  /// Notifies on every frame of a step or a shake, and whenever [from] or [to] change.
  late final Listenable frames = Listenable.merge([this, _step, _shake]);

  /// Shows [state] at once and ends any step or shake. Input during a cascade calls this with
  /// the controller's state before it is handled, so a tap always acts on the board the
  /// controller holds and never waits for an animation.
  void show(KlondikeState state) {
    _pending.clear();
    _from = state;
    _to = state;
    _shaking = const {};
    // Setting a value stops the controller, so no ticker is left running.
    _step.value = 1;
    _shake.value = 0;
    notifyListeners();
  }

  /// Moves the cards from [from] through each of [steps] in turn. Without [animate] (the system
  /// asks for reduced motion) the last step is shown at once.
  void play(
    KlondikeState from,
    List<KlondikeState> steps, {
    required bool animate,
  }) {
    if (!animate) {
      show(steps.last);
      return;
    }
    show(from);
    _pending.addAll(steps);
    _next();
  }

  /// Shakes [cards] sideways for a moment: the tap on them had no legal move.
  void shake(Set<int> cards) {
    _shaking = cards;
    unawaited(_shake.forward(from: 0));
  }

  /// How far [card] is pushed sideways by a shake right now, as a fraction of the card width.
  double shakeOffset(int card) {
    if (!_shaking.contains(card)) return 0;
    final t = _shake.value;
    // Three swings that die down, ending exactly where the card belongs.
    return shakeAmplitude * math.sin(t * 6 * math.pi) * (1 - t);
  }

  void _next() {
    _from = _to;
    _to = _pending.removeFirst();
    unawaited(_step.forward(from: 0));
    notifyListeners();
  }

  void _onStepStatus(AnimationStatus status) {
    if (status != AnimationStatus.completed) return;
    if (_pending.isNotEmpty) {
      _next();
    } else if (!identical(_from, _to)) {
      _from = _to;
      notifyListeners();
    }
  }

  void _onShakeStatus(AnimationStatus status) {
    if (status == AnimationStatus.completed) _shaking = const {};
  }

  @override
  void dispose() {
    _step.dispose();
    _shake.dispose();
    super.dispose();
  }
}
