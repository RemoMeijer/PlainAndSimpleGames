import 'dart:async';

import 'package:flutter/animation.dart';
import 'package:flutter/foundation.dart';
import 'package:plainsimplegames_core/games/klondike/state.dart';

import 'card_motion.dart';

/// How long a card shakes after a tap that has no legal move (docs/look.md §10.5).
const shakeDuration = Duration(milliseconds: 170);

/// How far apart the cards of the finish set off (§8.7).
const finishGap = Duration(milliseconds: 60);

/// When the deal starts after the sweep began, and when its first card sets off after that;
/// then one card every [dealGap] (§10.4).
const dealAfterSweep = Duration(milliseconds: 430);
const dealLead = Duration(milliseconds: 80);
const dealGap = Duration(milliseconds: 26);

/// The shake's keys in sheet points, evenly spaced: x 0 → −3 → 3 → −1.5 → 0 (§10.5).
const _shakeKeys = [0.0, -3.0, 3.0, -1.5, 0.0];

/// What the board shows and how its cards get there (docs/ARCHITECTURE.md §8, "Animating a group").
///
/// A group is a list of [states], each step from the one before, starting [starts] into the
/// group in [styles] (index 0 is the state the group starts from). Each card is drawn where
/// its legs put it at [time]. When the last card has arrived, only the last state is left and
/// no ticker runs (§9: nothing ticks while the board is idle).
///
/// Notifies when a step begins, when the group ends, and on [show]: when the status line and
/// the win card may change; [frames] also notifies on every animation frame, for the board.
final class BoardMotion extends ChangeNotifier {
  BoardMotion({required TickerProvider vsync, required KlondikeState shown})
    : _states = [shown],
      _group = AnimationController(vsync: vsync, value: 1),
      _shake = AnimationController(vsync: vsync, duration: shakeDuration) {
    _group
      ..addListener(_advance)
      ..addStatusListener(_onGroupStatus);
    _shake.addStatusListener(_onShakeStatus);
  }

  final AnimationController _group;
  final AnimationController _shake;

  List<KlondikeState> _states;
  List<Duration> _starts = const [Duration.zero];
  List<LegStyle> _styles = const [LegStyle.move];
  Duration _length = Duration.zero;
  int _reached = 0;
  bool _playing = false;
  bool _dealing = false;
  Set<int> _shaking = const {};
  Map<int, Rect> _dropped = const {};

  /// The group's states: where it starts, then every step.
  List<KlondikeState> get states => _states;

  /// When each step begins, from the start of the group.
  List<Duration> get starts => _starts;

  /// How the cards of each step move.
  List<LegStyle> get styles => _styles;

  /// The cards let go after a drag, and where on the board: the first step's legs of these set
  /// off from there, held up ([LegStyle.drop]), rather than from their places.
  Map<int, Rect> get dropped => _dropped;

  /// How far into the group the board is.
  Duration get time => _length * _group.value;

  /// The state of the last step that has begun: the board's tap handlers and move count follow
  /// it. Once the board is idle, what it shows.
  KlondikeState get to => _states[_reached];

  /// The index of [to] in [states]: how many steps have begun.
  int get step => _reached;

  /// Whether a group is under way.
  bool get isMoving => _playing;

  /// Whether a deal is under way: taps wait for it (§10.4).
  bool get isDealing => _dealing;

  /// Notifies on every frame of a group or a shake, and whenever [to] changes.
  late final Listenable frames = Listenable.merge([this, _group, _shake]);

  /// Shows [state] at once and ends any group or shake. Input during a group calls this with
  /// the controller's state before it is handled, so a tap always acts on the board the
  /// controller holds and never waits for an animation.
  void show(KlondikeState state) {
    _reset(state);
    notifyListeners();
  }

  void _reset(KlondikeState state) {
    _idle(state);
    _shaking = const {};
    // Setting a value stops the controller, so no ticker is left running.
    _group.value = 1;
    _shake.value = 0;
  }

  /// Moves the cards from [from] through [steps]: the first is the player's move, any after it
  /// the finish (input.dart's `tapGroup`), whose cards set off [finishGap] apart once the move
  /// has landed (§8.7). Cards [dropped] after a drag set off from there; with [from] as the only
  /// step they slide back to their places. Without [animate] (the system asks for reduced
  /// motion) the last step is shown at once.
  void play(
    KlondikeState from,
    List<KlondikeState> steps, {
    required bool animate,
    Map<int, Rect> dropped = const {},
  }) {
    if (!animate) return show(steps.last);
    final states = [from, ...steps];
    final landed = stepLength(LegStyle.move, from, steps.first);
    _start(
      states,
      [
        Duration.zero,
        Duration.zero,
        for (var k = 0; k < steps.length - 1; k++) landed + finishGap * k,
      ],
      List.filled(states.length, LegStyle.move),
      dropped: dropped,
    );
  }

  /// Deals [dealt] by hand, row by row, from all its cards on the stock place (§10.4). With
  /// [from], the cards on the table first sweep onto that place; without, the table is empty.
  /// Without [animate], or when [dealt] is no fresh deal, [dealt] is shown at once.
  void deal(KlondikeState? from, KlondikeState dealt, {required bool animate}) {
    final dealing = animate ? dealStates(dealt) : null;
    if (dealing == null) return show(dealt);
    final cards = dealing.length - 1;
    final first = from == null ? dealLead : dealAfterSweep + dealLead;
    _start(
      [?from, ...dealing],
      [
        Duration.zero,
        if (from != null) Duration.zero,
        for (var k = 0; k < cards; k++) first + dealGap * k,
      ],
      [
        LegStyle.sweep,
        if (from != null) LegStyle.sweep,
        for (var k = 0; k < cards; k++) LegStyle.deal,
      ],
      dealing: true,
    );
  }

  /// Plays [states] from the first, each step beginning [starts] into the group. The group is
  /// under way before anybody hears of it, so no listener sees the board idle in between.
  void _start(
    List<KlondikeState> states,
    List<Duration> starts,
    List<LegStyle> styles, {
    bool dealing = false,
    Map<int, Rect> dropped = const {},
  }) {
    _reset(states.first);
    _playing = true;
    _dealing = dealing;
    _dropped = dropped;
    _states = states;
    _starts = starts;
    _styles = styles;
    for (var i = 1; i < states.length; i++) {
      final end = starts[i] + stepLength(styles[i], states[i - 1], states[i]);
      if (end > _length) _length = end;
    }
    _group.duration = _length;
    unawaited(_group.forward(from: 0));
  }

  /// Shakes [cards] sideways for a moment: the tap on them had no legal move.
  void shake(Set<int> cards) {
    _shaking = cards;
    unawaited(_shake.forward(from: 0));
  }

  /// How far [card] is pushed sideways by a shake right now, in sheet points.
  double shakeOffset(int card) {
    if (!_shaking.contains(card)) return 0;
    final t = Curves.easeOut.transform(_shake.value) * (_shakeKeys.length - 1);
    final key = t.floor().clamp(0, _shakeKeys.length - 2);
    final (a, b) = (_shakeKeys[key], _shakeKeys[key + 1]);
    return a + (b - a) * (t - key);
  }

  void _advance() {
    final before = _reached;
    while (_reached < _states.length - 1 && _starts[_reached + 1] <= time) {
      _reached++;
    }
    if (_reached != before) notifyListeners();
  }

  void _onGroupStatus(AnimationStatus status) {
    if (status != AnimationStatus.completed) return;
    _idle(_states.last);
    notifyListeners();
  }

  /// Leaves only [state], with no group to play. Doesn't touch the controllers.
  void _idle(KlondikeState state) {
    _states = [state];
    _starts = const [Duration.zero];
    _styles = const [LegStyle.move];
    _length = Duration.zero;
    _reached = 0;
    _playing = false;
    _dealing = false;
    _dropped = const {};
  }

  void _onShakeStatus(AnimationStatus status) {
    if (status == AnimationStatus.completed) _shaking = const {};
  }

  @override
  void dispose() {
    _group.dispose();
    _shake.dispose();
    super.dispose();
  }
}
