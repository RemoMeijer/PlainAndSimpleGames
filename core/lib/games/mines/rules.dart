import 'dart:typed_data';

import '../../engine/deals_on_first_move.dart';
import '../../engine/fnv32.dart';
import '../../engine/rules.dart';
import 'deal.dart';
import 'generator.dart';
import 'grid.dart';
import 'move.dart';
import 'options.dart';
import 'state.dart';

/// Minesweeper's rules (docs/games/mines.md): the engine's `Rules` contract.
final class MinesRules
    implements
        Rules<MinesOptions, MinesDeal, MinesState, MinesMove>,
        DealsOnFirstMove<MinesOptions, MinesDeal, MinesMove> {
  const MinesRules();

  /// Stable forever: names the save file and the stats (sheet §1).
  @override
  String get id => 'mines';

  @override
  int get rulesVersion => 1;

  /// Easy, with the no-guess check on (sheet §2).
  @override
  MinesOptions get defaultOptions =>
      const MinesOptions(width: 9, height: 9, mines: 10, noGuess: true);

  /// Exactly `{"width": …, "height": …, "mines": …, "noGuess": …}` (sheet §2).
  @override
  Object? encodeOptions(MinesOptions o) => {
    'width': o.width,
    'height': o.height,
    'mines': o.mines,
    'noGuess': o.noGuess,
  };

  /// Accepts exactly the four keys of [encodeOptions] with values in the limits of sheet §2,
  /// and throws [FormatException] for anything else.
  @override
  MinesOptions decodeOptions(Object? json) {
    if (json
        case {
          'width': final int width,
          'height': final int height,
          'mines': final int mines,
          'noGuess': final bool noGuess,
        }
        when json.length == 4) {
      final options = MinesOptions(
        width: width,
        height: height,
        mines: mines,
        noGuess: noGuess,
      );
      if (options.isValid) return options;
    }
    throw const FormatException(
      'Minesweeper options are width and height 5–40, mines 1 to 25 % and noGuess',
    );
  }

  /// The preset whose width, height and mines match exactly, otherwise `custom` (sheet §2).
  @override
  String statsKey(MinesOptions o) {
    for (final (key, width, height, mines) in presets) {
      if (o.width == width && o.height == height && o.mines == mines) {
        return key;
      }
    }
    return 'custom';
  }

  /// The empty deal: the real one waits for the first move (sheet §4.1).
  @override
  MinesDeal deal(MinesOptions o, int seed) => MinesDeal.empty;

  /// The real deal around a first reveal: no-guess or plain by [MinesOptions.noGuess] (sheet
  /// §4.2, §4.3). Anything else, or options off the limits, gets the empty deal (§4.1).
  @override
  MinesDeal dealOnFirstMove(MinesOptions o, int seed, MinesMove first) {
    if (!o.isValid ||
        !first.isValid ||
        first.kind != MinesMoveKind.reveal ||
        first.cell >= o.width * o.height) {
      return MinesDeal.empty;
    }
    final place = o.noGuess ? noGuessMines : plainMines;
    return MinesDeal.placed(place(o, seed, first.cell));
  }

  /// The mine cells in increasing order (sheet §4.6).
  @override
  Object? encodeDeal(MinesDeal d) => d.mines;

  @override
  MinesDeal decodeDeal(Object? json) => MinesDeal.decode(json);

  /// The closed board for [deal], with every cell's neighbour count. Throws [FormatException]
  /// when the deal doesn't fit the options: a cell off the board, or a count that is neither 0
  /// nor the options' mines (sheet §4.6).
  @override
  MinesState start(MinesOptions o, MinesDeal deal) {
    final size = o.width * o.height;
    final mines = deal.mines;
    if ((mines.isNotEmpty && mines.length != o.mines) ||
        mines.any((cell) => cell >= size)) {
      throw const FormatException('The deal does not fit the board');
    }
    final cells = Uint8List(size);
    for (final mine in mines) {
      cells[mine] |= mineBit;
      for (final n in neighbours(mine, o.width, o.height)) {
        cells[n]++;
      }
    }
    return MinesState(
      width: o.width,
      height: o.height,
      mines: o.mines,
      dealt: mines.isNotEmpty,
      opened: 0,
      flags: 0,
      exploded: -1,
      cells: cells,
    );
  }

  /// The code is the move itself (sheet §5).
  @override
  int encodeMove(MinesMove m) => m.code;

  @override
  MinesMove? decodeMove(int code) => MinesMove.decode(code);

  /// Sheet §5's legality. Checks the move's structure first: a move value can be cast from any
  /// int.
  @override
  bool isLegal(MinesState s, MinesMove m) {
    if (!m.isValid ||
        m.cell >= s.cells.length ||
        !s.dealt ||
        outcome(s) != Outcome.playing) {
      return false;
    }
    final cell = s.cells[m.cell];
    final closedFree = cell & (openBit | flagBit) == 0;
    return switch (m.kind) {
      MinesMoveKind.reveal => closedFree,
      MinesMoveKind.flag => m.on ? closedFree : cell & flagBit != 0,
      MinesMoveKind.chord => _canChord(s, m.cell),
    };
  }

  /// An open number with exactly that many flags around it and a closed, unflagged neighbour.
  static bool _canChord(MinesState s, int cell) {
    final byte = s.cells[cell];
    final number = byte & countMask;
    if (byte & openBit == 0 || number == 0) return false;
    var flags = 0;
    var free = false;
    for (final n in neighbours(cell, s.width, s.height)) {
      final b = s.cells[n];
      if (b & flagBit != 0) {
        flags++;
      } else if (b & openBit == 0) {
        free = true;
      }
    }
    return flags == number && free;
  }

  /// Plays a move that [isLegal] allowed, on one copy of the board.
  @override
  MinesState apply(MinesState s, MinesMove m) {
    final cells = Uint8List.fromList(s.cells);
    var opened = s.opened;
    var flags = s.flags;
    var exploded = s.exploded;
    switch (m.kind) {
      case MinesMoveKind.flag:
        cells[m.cell] ^= flagBit;
        flags += m.on ? 1 : -1;
      case MinesMoveKind.reveal:
        opened += _reveal(cells, s.width, s.height, m.cell);
        if (cells[m.cell] & mineBit != 0) exploded = m.cell;
      case MinesMoveKind.chord:
        // Neighbour order is increasing index order, so the first mine is the lowest.
        for (final n in neighbours(m.cell, s.width, s.height)) {
          opened += _reveal(cells, s.width, s.height, n);
          if (exploded < 0 &&
              cells[n] & (mineBit | openBit) == mineBit | openBit) {
            exploded = n;
          }
        }
    }
    return MinesState(
      width: s.width,
      height: s.height,
      mines: s.mines,
      dealt: s.dealt,
      opened: opened,
      flags: flags,
      exploded: exploded,
      cells: cells,
    );
  }

  /// Opens [cell] if it is closed and unflagged and, from every 0 reached, its closed,
  /// unflagged neighbours (sheet §5), with an explicit queue. Returns how many cells it opened.
  static int _reveal(Uint8List cells, int width, int height, int cell) {
    final byte = cells[cell];
    if (byte & (openBit | flagBit) != 0) return 0;
    cells[cell] = byte | openBit;
    if (byte & (mineBit | countMask) != 0) return 1;
    var count = 1;
    final queue = [cell];
    for (var i = 0; i < queue.length; i++) {
      for (final n in neighbours(queue[i], width, height)) {
        final b = cells[n];
        if (b & (openBit | flagBit) != 0) continue;
        // A neighbour of a 0 is never a mine.
        cells[n] = b | openBit;
        count++;
        if (b & countMask == 0) queue.add(n);
      }
    }
    return count;
  }

  /// Lost once a mine is open; won once every safe cell is (sheet §5).
  @override
  Outcome outcome(MinesState s) {
    if (s.exploded >= 0) return Outcome.lost;
    if (s.dealt && s.opened == s.cells.length - s.mines) return Outcome.won;
    return Outcome.playing;
  }

  /// FNV-1a in exactly the order of sheet §3, because saves store the result.
  @override
  int hash(MinesState s) {
    var h = const Fnv32()
        .byte(s.width)
        .byte(s.height)
        .uint32(s.mines)
        .byte(s.dealt ? 1 : 0);
    for (final cell in s.cells) {
      h = h.byte(cell);
    }
    return h.uint32(s.exploded + 1).value;
  }
}
