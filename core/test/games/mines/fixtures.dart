import 'package:plainsimplegames_core/games/mines/deal.dart';
import 'package:plainsimplegames_core/games/mines/grid.dart';
import 'package:plainsimplegames_core/games/mines/move.dart';
import 'package:plainsimplegames_core/games/mines/options.dart';
import 'package:plainsimplegames_core/games/mines/rules.dart';
import 'package:plainsimplegames_core/games/mines/state.dart';
import 'package:test/test.dart';

const rules = MinesRules();

/// The started board drawn by [rows]: `*` a mine, `.` a safe cell, one line per row.
MinesState board(String rows) {
  final lines = rows.trim().split('\n').map((l) => l.trim()).toList();
  final cells = lines.join();
  final mines = [
    for (var i = 0; i < cells.length; i++)
      if (cells[i] == '*') i,
  ];
  final options = MinesOptions(
    width: lines.first.length,
    height: lines.length,
    mines: mines.length,
    noGuess: false,
  );
  return rules.start(options, MinesDeal.decode(mines));
}

/// What a player sees: `#` closed, `F` flag, `*` an open mine, a digit an open number.
String show(MinesState s) => [
  for (var y = 0; y < s.height; y++)
    [
      for (var x = 0; x < s.width; x++)
        switch (s.cells[cellIndex(x, y, s.width)]) {
          final b when b & flagBit != 0 => 'F',
          final b when b & openBit == 0 => '#',
          final b when b & mineBit != 0 => '*',
          final b => '${b & countMask}',
        },
    ].join(),
].join('\n');

/// Plays [m] after checking it is legal, and checks that [s] is left exactly as it was.
MinesState play(MinesState s, MinesMove m) {
  expect(rules.isLegal(s, m), isTrue, reason: 'move ${m.code} is legal');
  final cells = List.of(s.cells);
  final fields = (s.opened, s.flags, s.exploded);
  final after = rules.apply(s, m);
  expect(s.cells, cells, reason: 'apply left the board unchanged');
  expect((s.opened, s.flags, s.exploded), fields);
  return after;
}

/// Plays [moves] in order with [play].
MinesState playAll(MinesState s, List<MinesMove> moves) => moves.fold(s, play);

MinesMove cast(int code) => code as MinesMove;
