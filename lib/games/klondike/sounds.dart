import 'package:plainsimplegames_core/games/klondike/events.dart';
import 'package:plainsimplegames_core/games/klondike/move.dart';
import 'package:plainsimplegames_core/games/klondike/state.dart';

import '../../platform/sound.dart';
import '../../session/sound_effects.dart';
import 'card_motion.dart';
import 'motion.dart';

/// The sounds of what a move did (docs/games/klondike.md §6, docs/look.md §11).
List<SoundEffect> moveSounds(
  KlondikeState before,
  KlondikeMove move,
  KlondikeState after,
) => [
  for (final event in events(before, move, after))
    switch (event.kind) {
      KlondikeEventKind.moved ||
      KlondikeEventKind.toFoundation => SoundEffect.place,
      KlondikeEventKind.flipped || KlondikeEventKind.drew => SoundEffect.flip,
      KlondikeEventKind.recycled => SoundEffect.deal,
      KlondikeEventKind.won => SoundEffect.win,
    },
];

/// Plays the board's sounds in time with [motion]: each step's as it begins, which is when its
/// cards set off and an exposed card starts to flip (look.md §10.1, §10.2). The "place" clip is
/// the slide and the settle, so it lands with the card.
///
/// A played step sounds its moves' events; an undone one is silent (its chip has pressed). The
/// sweep before a deal riffles, and so does a deal without a sweep as its first card sets off;
/// then every other dealt card is placed (§10.4). A group cut short stays quiet from there on.
final class BoardSounds {
  BoardSounds(this._motion, this._sound) {
    _motion.addListener(_onMotion);
  }

  final BoardMotion _motion;
  final SoundEffects _sound;

  /// The moves of the group about to play, step by step.
  List<KlondikeMove> _moves = const [];

  /// The group heard so far, by identity, and how many of its steps.
  List<KlondikeState> _states = const [];
  int _heard = 0;

  /// Call before the board plays [moves] from [before] through [steps] (no moves for an undo).
  /// Without [animate] the board jumps to the end, and each sound of the group plays once now:
  /// sounds still play with reduced motion (look.md §10.9).
  void play(
    KlondikeState before,
    List<KlondikeMove> moves,
    List<KlondikeState> steps, {
    required bool animate,
  }) {
    _moves = moves;
    if (animate) return;
    final sounds = <SoundEffect>{
      for (final (i, move) in moves.indexed)
        ...moveSounds(i == 0 ? before : steps[i - 1], move, steps[i]),
    };
    sounds.forEach(_sound.play);
  }

  /// Call before the board deals: without [animate] it riffles now, as the deal appears.
  void deal({required bool animate}) {
    if (!animate) _sound.play(SoundEffect.deal);
  }

  void _onMotion() {
    if (!identical(_motion.states, _states)) {
      _states = _motion.states;
      _heard = 0;
    }
    while (_heard < _motion.step) {
      _heard++;
      _stepSounds(_heard).forEach(_sound.play);
    }
  }

  List<SoundEffect> _stepSounds(int step) {
    final styles = _motion.styles;
    final style = styles[step];
    if (style == LegStyle.sweep) return const [SoundEffect.deal];
    if (style == LegStyle.deal) {
      final card = step - styles.indexOf(LegStyle.deal);
      return [
        if (card == 0 && styles[1] != LegStyle.sweep) SoundEffect.deal,
        if (card.isEven) SoundEffect.place,
      ];
    }
    if (step > _moves.length) return const [];
    return moveSounds(_states[step - 1], _moves[step - 1], _states[step]);
  }

  void dispose() => _motion.removeListener(_onMotion);
}
