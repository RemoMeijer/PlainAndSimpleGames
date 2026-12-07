import 'package:plainsimplegames_core/games/mines/grid.dart';
import 'package:plainsimplegames_core/games/mines/move.dart';
import 'package:plainsimplegames_core/games/mines/rules.dart';
import 'package:plainsimplegames_core/games/mines/state.dart';

const _rules = MinesRules();

/// The move a tap on [cell] plays in [state] (docs/games/mines.md §7): reveal, or chord on an
/// open number; with [flagMode] on, the flag instead. Before the deal a tap always reveals, flag
/// mode or not (nothing can be flagged yet), and the session deals around it (§4.4). Null when the
/// tap means nothing.
MinesMove? tapMove(MinesState state, int cell, {bool flagMode = false}) {
  if (!state.dealt) return MinesMove.reveal(cell);
  return flagMode ? _flag(state, cell) : _open(state, cell);
}

/// The move a long-press on [cell] plays in [state]: the flag on or off, or with [flagMode] on
/// what a tap plays without it. Nothing before the deal (§7).
MinesMove? longPressMove(MinesState state, int cell, {bool flagMode = false}) {
  if (!state.dealt) return null;
  return flagMode ? _open(state, cell) : _flag(state, cell);
}

MinesMove? _open(MinesState state, int cell) =>
    _legal(state, MinesMove.reveal(cell)) ??
    _legal(state, MinesMove.chord(cell));

MinesMove? _flag(MinesState state, int cell) =>
    _legal(state, MinesMove.flag(cell, on: state.cells[cell] & flagBit == 0));

MinesMove? _legal(MinesState state, MinesMove move) =>
    _rules.isLegal(state, move) ? move : null;
