import 'dart:typed_data';

import '../../engine/fnv32.dart';
import '../../engine/rules.dart';
import 'bank.dart';
import 'deal.dart';
import 'grid.dart';
import 'move.dart';
import 'options.dart';
import 'state.dart';

/// Sudoku's rules (docs/games/sudoku.md): the engine's `Rules` contract. The game deals up
/// front from the bank, so it doesn't wait for a first move.
final class SudokuRules
    implements Rules<SudokuOptions, SudokuDeal, SudokuState, SudokuMove> {
  const SudokuRules();

  /// Stable forever: names the save file and the stats (sheet §1).
  @override
  String get id => 'sudoku';

  @override
  int get rulesVersion => 1;

  /// Easy (C4).
  @override
  SudokuOptions get defaultOptions =>
      const SudokuOptions(level: BankLevel.easy);

  /// Exactly `{"level": "easy"}`, `"medium"` or `"hard"` (sheet §2).
  @override
  Object? encodeOptions(SudokuOptions o) => {'level': o.level.name};

  /// Accepts exactly what [encodeOptions] gives, and throws [FormatException] for anything
  /// else: no other level name, no extra keys.
  @override
  SudokuOptions decodeOptions(Object? json) {
    if (json case {'level': final String name} when json.length == 1) {
      for (final level in BankLevel.values) {
        if (level.name == name) return SudokuOptions(level: level);
      }
    }
    throw const FormatException(
      'Sudoku options are {"level": "easy"}, "medium" or "hard"',
    );
  }

  /// `easy`, `medium` or `hard` (sheet §2), stable forever.
  @override
  String statsKey(SudokuOptions o) => o.level.name;

  @override
  SudokuDeal deal(SudokuOptions o, int seed) => SudokuDeal.dealt(o.level, seed);

  /// The 81-digit string (sheet §4.3): saves store the puzzle, not the seed, so a new bank or
  /// disguise never changes a saved game.
  @override
  Object? encodeDeal(SudokuDeal d) => d.encode();

  @override
  SudokuDeal decodeDeal(Object? json) => SudokuDeal.decode(json);

  /// The deal's numbers as the givens, no notes. Never throws: a decoded deal has no clash,
  /// and its level can't be told from the puzzle without grading it, so any deal fits any
  /// level.
  @override
  SudokuState start(SudokuOptions o, SudokuDeal deal) => SudokuState(
    given: Uint8List.fromList([for (final n in deal.puzzle) n == 0 ? 0 : 1]),
    cells: Uint8List.fromList(deal.puzzle),
    notes: Uint16List(cellCount),
  );

  /// The code is the move itself (sheet §5).
  @override
  int encodeMove(SudokuMove m) => m.code;

  @override
  SudokuMove? decodeMove(int code) => SudokuMove.decode(code);

  /// Sheet §5's legality. A number that clashes is legal: the game doesn't judge (§7).
  @override
  bool isLegal(SudokuState s, SudokuMove m) {
    if (!m.isValid || outcome(s) != Outcome.playing) return false;
    final cell = m.cell;
    final number = s.cells[cell];
    return switch (m.kind) {
      SudokuMoveKind.put => !s.isGiven(cell) && number != m.number,
      SudokuMoveKind.erase =>
        !s.isGiven(cell) && (number != 0 || s.notes[cell] != 0),
      SudokuMoveKind.noteOn => number == 0 && !s.hasNote(cell, m.number),
      SudokuMoveKind.noteOff => number == 0 && s.hasNote(cell, m.number),
    };
  }

  /// Plays a move that [isLegal] allowed. Copies only the lists the move changes, so a move
  /// that leaves the notes as they were shares them with [s].
  @override
  SudokuState apply(SudokuState s, SudokuMove m) {
    final cell = m.cell;
    var cells = s.cells;
    var notes = s.notes;
    switch (m.kind) {
      case SudokuMoveKind.put:
        cells = Uint8List.fromList(s.cells)..[cell] = m.number;
        notes = _tidy(s.notes, cell, m.number);
      case SudokuMoveKind.erase:
        if (s.cells[cell] != 0) cells = Uint8List.fromList(s.cells)..[cell] = 0;
        if (s.notes[cell] != 0) {
          notes = Uint16List.fromList(s.notes)..[cell] = 0;
        }
      case SudokuMoveKind.noteOn || SudokuMoveKind.noteOff:
        notes = Uint16List.fromList(s.notes)..[cell] ^= 1 << (m.number - 1);
    }
    return SudokuState(given: s.given, cells: cells, notes: notes);
  }

  /// [notes] after [number] went into [cell] (sheet §5): the cell's own marks cleared and
  /// [number]'s mark taken off its 20 peers. Uses only the board, never the solution. Returns
  /// [notes] itself when nothing changes.
  static Uint16List _tidy(Uint16List notes, int cell, int number) {
    final bit = 1 << (number - 1);
    final changes =
        notes[cell] != 0 || peers[cell].any((peer) => notes[peer] & bit != 0);
    if (!changes) return notes;
    final tidied = Uint16List.fromList(notes)..[cell] = 0;
    for (final peer in peers[cell]) {
      tidied[peer] &= ~bit;
    }
    return tidied;
  }

  /// Won when every cell holds a number and none clashes (sheet §9). With a unique puzzle that
  /// is exactly the solution, so the state needs no solution. Never lost (C2).
  @override
  Outcome outcome(SudokuState s) {
    for (var cell = 0; cell < cellCount; cell++) {
      if (s.cells[cell] == 0) return Outcome.playing;
    }
    for (var cell = 0; cell < cellCount; cell++) {
      if (clashes(s.cells, cell)) return Outcome.playing;
    }
    return Outcome.won;
  }

  /// FNV-1a in exactly the order of sheet §3, because saves store the result.
  @override
  int hash(SudokuState s) {
    var h = const Fnv32();
    for (var cell = 0; cell < cellCount; cell++) {
      h = h
          .byte(s.cells[cell] | (s.isGiven(cell) ? 16 : 0))
          .byte(s.notes[cell] & 0xFF)
          .byte(s.notes[cell] >> 8);
    }
    return h.value;
  }
}
