import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:plainsimplegames_core/games/chess/board.dart';
import 'package:plainsimplegames_core/games/chess/book.dart';
import 'package:plainsimplegames_core/games/chess/fen.dart';
import 'package:plainsimplegames_core/games/chess/move.dart';

import '../../tool/chess_book.dart';

/// A small list in the format of lichess-org/chess-openings, typed by hand: two lines that
/// meet in one position by another move order, a joke and Fool's Mate.
const _a = [
  'C50\tItalian Game\t1. e4 e5 2. Nf3 Nc6 3. Bc4',
  'C60\tRuy Lopez\t1. e4 e5 2. Nf3 Nc6 3. Bb5',
  'C45\tScotch Game\t1. e4 e5 2. Nf3 Nc6 3. d4 exd4 4. Nxd4',
  'C42\tPetrov Defense\t1. e4 e5 2. Nf3 Nf6',
  'B20\tSicilian Defense\t1. e4 c5',
  'B50\tSicilian Defense: Modern\t1. e4 c5 2. Nf3 d6',
  'C00\tFrench Defense\t1. e4 e6',
  'B10\tCaro-Kann Defense\t1. e4 c6',
  'D06\tQueen\'s Gambit\t1. d4 d5 2. c4',
  'D30\tQueen\'s Gambit Declined\t1. d4 d5 2. c4 e6 3. Nc3',
  'D30\tQueen\'s Gambit Declined: by transposition\t1. c4 e6 2. d4 d5 3. Nf3',
  'A04\tZukertort Opening\t1. Nf3',
  'C20\tKing\'s Pawn Game: Bongcloud Attack\t1. e4 e5 2. Ke2',
  'A02\tBarnes Opening: Fool\'s Mate\t1. f3 e5 2. g4 Qh4#',
];

/// Scores in centipawns from White's side, after the moves on the left; every other position of
/// [_a] scores 0.
const _scores = {
  // Mate next move.
  'f2f3 e7e5 g2g4': -3000,
  // As far below Black's best as a book move may be, and one further.
  'e2e4 e7e5 g1f3 g8f6': maxLoss,
  'e2e4 c7c6': maxLoss + 1,
};

int _sq(String name) => squareNamed(name);

String _san(String fen, String san) {
  final move = sanMove(boardFromFen(fen), san);
  final decoded = ChessMove.decode(move & moveCodeMask)!;
  final promotion = decoded.promotion == 0 ? '' : ' nbrq'[decoded.promotion];
  return '${squareName(decoded.from)}${squareName(decoded.to)}$promotion';
}

void main() {
  group('the SAN reader', () {
    const castles = 'r3k2r/8/8/8/8/8/8/R3K2R w KQkq - 0 1';
    const knights = '4k3/8/8/8/8/5N2/8/1N2K3 w - - 0 1';
    const rooks = '4k3/8/8/R7/8/8/8/R3K3 w - - 0 1';
    const queens = '1k6/8/8/8/4Q2Q/8/8/K6Q w - - 0 1';
    const pawns = '3r3k/4P3/8/3pP3/8/8/8/4K3 w - d6 0 1';

    test('castling, both ways and either spelling', () {
      expect(_san(castles, 'O-O'), 'e1g1');
      expect(_san(castles, 'O-O-O'), 'e1c1');
      expect(_san(castles, '0-0'), 'e1g1');
    });

    test('disambiguation by file, rank and both', () {
      expect(_san(knights, 'Nbd2'), 'b1d2');
      expect(_san(knights, 'Nfd2'), 'f3d2');
      expect(_san(rooks, 'R1a3'), 'a1a3');
      expect(_san(rooks, 'R5a3'), 'a5a3');
      expect(_san(queens, 'Qh4e1'), 'h4e1');
    });

    test('pawn captures, en passant, promotion, check marks', () {
      expect(_san(pawns, 'exd6'), 'e5d6');
      expect(_san(pawns, 'exd8=Q+'), 'e7d8q');
      expect(_san(pawns, 'exd8N!?'), 'e7d8n');
      expect(_san(pawns, 'e6'), 'e5e6');
    });

    test('refuses what is illegal, ambiguous or not a move', () {
      for (final (fen, san) in [
        (knights, 'Nd2'),
        (rooks, 'Ra3'),
        (startFen, 'e5'),
        (startFen, 'O-O'),
        (startFen, 'Nxf3'),
        (pawns, 'd8=Q'),
        (pawns, 'e8'),
        (startFen, 'Pe4'),
        (startFen, 'hello'),
      ]) {
        expect(
          () => sanMove(boardFromFen(fen), san),
          throwsFormatException,
          reason: san,
        );
      }
    });
  });

  group('encoding', () {
    final lines = [
      (name: 'a', moves: _codes('d2d4 d7d5 c2c4 e7e6 b1c3')),
      (name: 'b', moves: _codes('c2c4 e7e6 d2d4 d7d5 g1f3')),
      // Back to the start position: a cycle.
      (name: 'c', moves: _codes('g1f3 g8f6 f3g1 f6g8 e2e4')),
    ];

    test('the reader gives back what was counted', () {
      final counts = countLines(lines);
      final book = EncodedBook(encodeBook(counts));
      for (final MapEntry(:key, value: moves) in counts.entries) {
        final read = {for (final m in book.movesAt(key)) m.move.code: m.weight};
        expect(read, moves);
      }
    });

    test('an empty book', () {
      expect(encodeBook(countLines([])), '');
      expect(EncodedBook('').movesAt(1), isEmpty);
    });

    test('a damaged string is a FormatException', () {
      final good = encodeBook(countLines(lines));
      for (final bad in [
        good.substring(0, good.length - 1),
        '$good!!',
        "'$good",
        '}!',
        '!}',
      ]) {
        expect(
          () => EncodedBook(bad).movesAt(0),
          throwsFormatException,
          reason: bad,
        );
      }
    });

    test('weights: exact when small, scaled when large, capped', () {
      int of(int i) => bookWeights[i];
      expect(weightIndexes([3, 2, 1]).map(of), [3, 2, 1]);
      expect(weightIndexes([1000]).map(of), [256]);
      expect(weightIndexes([1000, 500, 1]).map(of), [256, 128, 1]);
      expect(weightIndexes([100, 1]).map(of), [3, 1]);
    });
  });

  group('the script', () {
    late Directory dir;
    late File book;
    late File scores;
    late File evals;
    final log = <String>[];

    void make() => makeBook(
      input: dir,
      evals: evals,
      book: book,
      scores: scores,
      log: log.add,
    );

    setUpAll(() {
      dir = Directory.systemTemp.createTempSync('chess_book');
      for (final letter in 'abcde'.split('')) {
        File('${dir.path}/$letter.tsv').writeAsStringSync(
          ['eco\tname\tpgn', if (letter == 'a') ..._a, ''].join('\n'),
        );
      }
      book = File('${dir.path}/book.dart')
        ..writeAsStringSync(
          'before\n'
          '// The book starts here: tool/chess_book.dart writes it.\n'
          "const _book = '';\n"
          '// The book ends here.\n'
          'after\n',
        );
      scores = File('${dir.path}/scores.tsv');
      final special = {
        for (final MapEntry(key: moves, value: score) in _scores.entries)
          evalKey(_after(moves)): score,
      };
      final unknown = evalKey(_after('e2e4 e7e6'));
      evals = File('${dir.path}/evals.tsv')
        ..writeAsStringSync(
          [
            for (final key in positionsOf(linesIn(dir)))
              if (key != unknown) '$key\t${special[key] ?? 0}\t30',
          ].join('\n'),
        );
      make();
    });

    tearDownAll(() => dir.deleteSync(recursive: true));

    test('drops jokes by name, and moves that lose too much or have no score, '
        'with what follows', () {
      expect(log, contains('lines read: ${_a.length}'));
      expect(
        log,
        contains("dropped as a joke: King's Pawn Game: Bongcloud Attack"),
      );
      expect(
        log,
        contains(
          "dropped as unsound: Barnes Opening: Fool's Mate, from ply 3 "
          '(g2g4)',
        ),
      );
      expect(
        log,
        contains('dropped as unsound: Caro-Kann Defense, from ply 2 (c7c6)'),
      );
      expect(
        log,
        contains('dropped as unsound: French Defense, from ply 2 (e7e6)'),
      );
      expect(log.where((l) => l.startsWith('dropped')), hasLength(4));
      expect(log.where((l) => l.startsWith('up to 8 plies:')), hasLength(1));
    });

    test('writes between the markers, the same bytes on a second run', () {
      final first = (book.readAsStringSync(), scores.readAsStringSync());
      expect(first.$1, startsWith('before\n'));
      expect(first.$1, endsWith('// The book ends here.\nafter\n'));
      expect(first.$1, contains('// 13 named lines: '));
      make();
      expect((book.readAsStringSync(), scores.readAsStringSync()), first);
    });

    test('names file and line of a move it cannot read', () {
      final broken = File('${dir.path}/broken.tsv')
        ..writeAsStringSync('eco\tname\tpgn\nA00\tX\t1. e4 e4\n');
      expect(
        () => readLines([broken]),
        throwsA(
          isA<FormatException>().having(
            (e) => e.message,
            'message',
            contains('broken.tsv:2: Not a legal move: e4'),
          ),
        ),
      );
    });
  });
}

/// The board after [moves] from the start position.
Board _after(String moves) {
  final board = boardFromFen(startFen);
  for (final code in _codes(moves)) {
    board.make(board.withFlags(code));
  }
  return board;
}

List<int> _codes(String moves) => [
  for (final m in moves.split(' '))
    _sq(m.substring(0, 2)) | _sq(m.substring(2, 4)) << 6,
];
