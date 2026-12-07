import 'package:plainsimplegames_core/engine/rules.dart';
import 'package:plainsimplegames_core/games/mines/deal.dart';
import 'package:plainsimplegames_core/games/mines/move.dart';
import 'package:plainsimplegames_core/games/mines/options.dart';
import 'package:test/test.dart';

import 'fixtures.dart';

MinesMove _reveal(int cell) => MinesMove.reveal(cell);
MinesMove _flag(int cell) => MinesMove.flag(cell, on: true);
MinesMove _unflag(int cell) => MinesMove.flag(cell, on: false);
MinesMove _chord(int cell) => MinesMove.chord(cell);

/// Every move of every kind on every cell of [s], and one cell past it.
Iterable<MinesMove> _allMoves(int cells) sync* {
  for (var c = 0; c <= cells; c++) {
    yield* [_reveal(c), _flag(c), _unflag(c), _chord(c)];
  }
}

/// Mines at 0 and 2; cell 1 shows 2 and cell 6 shows 2.
final _twoMines = board('''
  *.*..
  .....
  .....
  .....
  .....
''');

void main() {
  group('legality', () {
    test('the empty deal refuses every move', () {
      const options = MinesOptions(
        width: 9,
        height: 9,
        mines: 10,
        noGuess: true,
      );
      final s = rules.start(options, MinesDeal.empty);
      expect(_allMoves(81).where((m) => rules.isLegal(s, m)), isEmpty);
    });

    test('a cell off the board and kind 3 are never legal', () {
      final s = _twoMines;
      expect(rules.isLegal(s, _reveal(25)), isFalse);
      expect(rules.isLegal(s, _flag(1599)), isFalse);
      expect(rules.isLegal(s, cast(3)), isFalse);
      expect(rules.isLegal(s, cast(-4)), isFalse);
      expect(rules.isLegal(s, cast(1 << 13)), isFalse);
    });

    test('reveal: a closed, unflagged cell only', () {
      final s = playAll(_twoMines, [_reveal(1), _flag(3)]);
      expect(rules.isLegal(s, _reveal(4)), isTrue);
      expect(
        rules.isLegal(s, _reveal(0)),
        isTrue,
      ); // a mine is still a legal tap
      expect(rules.isLegal(s, _reveal(1)), isFalse); // open
      expect(rules.isLegal(s, _reveal(3)), isFalse); // flagged
    });

    test('flag on a closed, unflagged cell; off a flagged one', () {
      final s = playAll(_twoMines, [_reveal(1), _flag(3)]);
      expect(rules.isLegal(s, _flag(4)), isTrue);
      expect(rules.isLegal(s, _flag(3)), isFalse);
      expect(rules.isLegal(s, _flag(1)), isFalse);
      expect(rules.isLegal(s, _unflag(3)), isTrue);
      expect(rules.isLegal(s, _unflag(4)), isFalse);
      expect(rules.isLegal(s, _unflag(1)), isFalse);
    });

    test('flags have no limit', () {
      final s = playAll(_twoMines, [for (var c = 10; c < 25; c++) _flag(c)]);
      expect(s.flags, 15);
    });

    test(
      'chord: an open number with exactly its flags and a free neighbour',
      () {
        final open = play(_twoMines, _reveal(1));
        expect(rules.isLegal(open, _chord(1)), isFalse); // no flags
        final one = play(open, _flag(0));
        expect(rules.isLegal(one, _chord(1)), isFalse); // too few
        final two = play(one, _flag(2));
        expect(rules.isLegal(two, _chord(1)), isTrue);
        expect(
          rules.isLegal(play(two, _flag(5)), _chord(1)),
          isFalse,
        ); // too many
        expect(rules.isLegal(two, _chord(6)), isFalse); // closed
        // Every neighbour open or flagged: nothing left to open.
        final done = play(two, _chord(1));
        expect(rules.isLegal(done, _chord(1)), isFalse);
        // An open 0 is never a chord.
        final zero = play(_twoMines, _reveal(24));
        expect(rules.isLegal(zero, _chord(24)), isFalse);
      },
    );

    test('a lost or won game refuses every move', () {
      final lost = play(_twoMines, _reveal(0));
      expect(_allMoves(25).where((m) => rules.isLegal(lost, m)), isEmpty);
      final won = playAll(_twoMines, [_reveal(24), _reveal(1)]);
      expect(rules.outcome(won), Outcome.won);
      expect(_allMoves(25).where((m) => rules.isLegal(won, m)), isEmpty);
    });
  });

  group('reveal and flood fill', () {
    test('a number opens just itself', () {
      final s = play(_twoMines, _reveal(6));
      expect(show(s).split('\n').first, '#####');
      expect(show(s).split('\n')[1], '#2###');
      expect(s.opened, 1);
    });

    test('a 0 opens the area around it and stops at numbers', () {
      final s = play(
        board('''
          *....
          .....
          .....
          ..*..
          .....
        '''),
        _reveal(4),
      );
      expect(show(s), '#1000\n#1000\n#1110\n###10\n###10');
      expect(s.opened, 16);
      expect(rules.outcome(s), Outcome.playing);
    });

    test('a board with no 0s opens one cell at a time', () {
      var s = board('''
        .....
        .*.*.
        .....
        .*.*.
        .....
      ''');
      for (final cell in [0, 2, 12, 24]) {
        final before = s.opened;
        s = play(s, _reveal(cell));
        expect(s.opened, before + 1);
      }
    });

    test('flagged cells stop the flood and stay closed', () {
      var s = board('''
        .....
        .....
        .....
        .....
        ....*
      ''');
      s = playAll(s, [for (var y = 0; y < 5; y++) _flag(y * 5 + 2)]);
      s = play(s, _reveal(0));
      expect(show(s), '00F##\n00F##\n00F##\n00F##\n00F##');
      expect(s.opened, 10);
    });

    test('a 40 × 40 board opens in one move and is won', () {
      final rows = ['*${'.' * 39}', for (var y = 1; y < 40; y++) '.' * 40];
      final s = play(board(rows.join('\n')), _reveal(1599));
      expect(s.opened, 1599);
      expect(rules.outcome(s), Outcome.won);
    });

    test('a mine loses the game', () {
      final s = play(_twoMines, _reveal(2));
      expect((s.exploded, s.opened), (2, 1));
      expect(rules.outcome(s), Outcome.lost);
    });
  });

  group('chord', () {
    test('with the right flags opens the rest, each with flood fill', () {
      final s = playAll(_twoMines, [_reveal(1), _flag(0), _flag(2), _chord(1)]);
      expect(show(s).split('\n').take(2), ['F2F##', '121##']);
      expect(rules.outcome(s), Outcome.playing);
      // Cell 4 is a 0 whose flood opens the rest.
      final won = playAll(s, [_reveal(3), _reveal(4)]);
      expect(rules.outcome(won), Outcome.won);
    });

    test(
      'with wrong flags opens every neighbour; two mines: the lowest exploded',
      () {
        final s = playAll(_twoMines, [
          _reveal(6),
          _flag(10),
          _flag(11),
          _chord(6),
        ]);
        // Cell 12 is a 0, so its flood opens the rest of the board.
        expect(show(s), '*2*10\n12110\nFF000\n00000\n00000');
        expect(s.exploded, 0);
        expect(rules.outcome(s), Outcome.lost);
      },
    );
  });

  test('win: every safe cell open, whatever the flags', () {
    var s = board('''
      *....
      .....
      .....
      .....
      .....
    ''');
    s = playAll(s, [_flag(6), _reveal(1), _reveal(5)]);
    expect(rules.outcome(s), Outcome.playing);
    s = playAll(s, [_unflag(6), _reveal(6)]);
    expect(rules.outcome(s), Outcome.playing);
    s = play(s, _reveal(24));
    expect((s.opened, rules.outcome(s)), (24, Outcome.won));
  });

  // Frozen forever: saves store the hash. Computed from sheet §3's byte order, not this code.
  test('hash', () {
    const small = MinesOptions(width: 5, height: 5, mines: 2, noGuess: false);
    expect(rules.hash(rules.start(small, MinesDeal.empty)), 3727678437);
    final dealt = rules.start(small, rules.decodeDeal([0, 6]));
    expect(rules.hash(playAll(dealt, [_flag(24), _reveal(6)])), 3871792000);
  });
}
