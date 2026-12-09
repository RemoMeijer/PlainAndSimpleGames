import 'package:flutter/foundation.dart';
import 'package:plainsimplegames_core/engine/rules.dart';
import 'package:plainsimplegames_core/games/sudoku/move.dart';
import 'package:plainsimplegames_core/games/sudoku/rules.dart';
import 'package:plainsimplegames_core/games/sudoku/state.dart';

import 'prefs.dart';

const _rules = SudokuRules();

/// The pad's Erase key, beside the numbers 1–9.
const eraseKey = 0;

/// What the player has chosen on screen (docs/games/sudoku.md §7): never saved, never part of
/// a move. In Cell first a [selected] cell waits for a key; in Number first a [picked] key
/// (1–9 or [eraseKey]) waits for cells.
@immutable
final class SudokuInput {
  const SudokuInput({
    this.order = InputOrder.cellFirst,
    this.pencil = false,
    this.selected,
    this.picked,
  });

  final InputOrder order;

  /// Pencil: a number key toggles a mark; Pen (false) writes the number.
  final bool pencil;
  final int? selected;
  final int? picked;

  /// The same choices in [order], with nothing selected or picked (switching clears both).
  SudokuInput withOrder(InputOrder order) =>
      SudokuInput(order: order, pencil: pencil);

  SudokuInput withPencil(bool pencil) => SudokuInput(
    order: order,
    pencil: pencil,
    selected: selected,
    picked: picked,
  );

  /// Nothing selected or picked, as for a new game.
  SudokuInput get cleared => SudokuInput(order: order, pencil: pencil);

  SudokuInput _select(int? cell) =>
      SudokuInput(order: order, pencil: pencil, selected: cell);

  SudokuInput _pick(int? key) =>
      SudokuInput(order: order, pencil: pencil, picked: key);

  /// The number the board highlights in [state] (sheet §7): the selected cell's in Cell first,
  /// the picked one in Number first; 0 for none.
  int highlighted(SudokuState state) => switch (order) {
    InputOrder.cellFirst => selected == null ? 0 : state.cells[selected!],
    InputOrder.numberFirst => picked ?? 0,
  };

  /// What a tap on [cell] does in [state].
  SudokuTap tapCell(SudokuState state, int cell) {
    if (_over(state)) return SudokuTap(this);
    switch (order) {
      case InputOrder.cellFirst:
        return SudokuTap(_select(selected == cell ? null : cell));
      case InputOrder.numberFirst:
        final number = state.cells[cell];
        // A filled cell is never written over (a slipped finger must not cost a number), so it
        // picks its number instead; only Erase empties a number of the player's.
        if (number != 0 && (state.isGiven(cell) || picked != eraseKey)) {
          return SudokuTap(_pick(number));
        }
        final key = picked;
        if (key == null) {
          return SudokuTap(this, refused: (key: false, at: cell));
        }
        return _play(state, cell, key);
    }
  }

  /// What a tap on [key] (1–9 or [eraseKey]) does in [state].
  SudokuTap tapKey(SudokuState state, int key) {
    if (_over(state)) return SudokuTap(this);
    switch (order) {
      case InputOrder.cellFirst:
        final cell = selected;
        // Also tells a player who meant Number first which order is on.
        if (cell == null) return SudokuTap(this, refused: (key: true, at: key));
        return _play(state, cell, key);
      case InputOrder.numberFirst:
        return SudokuTap(_pick(picked == key ? null : key));
    }
  }

  /// [key] on [cell]: the move it means, or the cell refusing when that move isn't legal.
  SudokuTap _play(SudokuState state, int cell, int key) {
    // A number never replaces another (sheet §7): Erase first.
    if (!pencil && key != eraseKey && state.cells[cell] != 0) {
      return SudokuTap(this, refused: (key: false, at: cell));
    }
    final move = key == eraseKey
        ? SudokuMove.erase(cell)
        : pencil
        ? SudokuMove.note(cell, key, on: !state.hasNote(cell, key))
        : SudokuMove.put(cell, key);
    return _rules.isLegal(state, move)
        ? SudokuTap(this, move: move)
        : SudokuTap(this, refused: (key: false, at: cell));
  }

  /// A won game takes no taps, and they make no sound.
  static bool _over(SudokuState state) =>
      _rules.outcome(state) != Outcome.playing;

  @override
  bool operator ==(Object other) =>
      other is SudokuInput &&
      other.order == order &&
      other.pencil == pencil &&
      other.selected == selected &&
      other.picked == picked;

  @override
  int get hashCode => Object.hash(order, pencil, selected, picked);
}

/// What shakes when a tap is refused: a pad [key] (1–9 or [eraseKey]) or a cell, [at].
typedef Refused = ({bool key, int at});

/// The result of a tap: the [input] after it, and either a legal [move] to play, a [refused]
/// tap (the shake and the "can't" sound, sheet §6), or neither.
@immutable
final class SudokuTap {
  const SudokuTap(this.input, {this.move, this.refused});

  final SudokuInput input;
  final SudokuMove? move;
  final Refused? refused;
}
