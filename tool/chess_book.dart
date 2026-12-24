// Makes the chess bot's opening book from the opening names list and writes it into
// core/lib/games/chess/book.dart (docs/games/chess.md §8.6):
//
//   dart run tool/chess_book.dart DIR [--plies=N] [--budget=NODES]     (from the repo root)
//
// DIR holds a.tsv … e.tsv of github.com/lichess-org/chess-openings (CC0), each with the header
// line `eco<TAB>name<TAB>pgn`. --plies keeps only the first N plies of every line; without it
// lines are whole. The same input and options give byte-identical files: nothing depends on
// the clock, on chance or on the number of cores.
//
// Besides the book it writes core/test/games/chess/bot/book_scores.tsv: for every position of
// the book, the score of its best move and of each book move, as the soundness check saw them,
// so that the tests can hold the book to them without searching again.
import 'dart:io';
import 'dart:isolate';
import 'dart:math';
import 'dart:typed_data';

import 'package:plainsimplegames_core/games/chess/board.dart';
import 'package:plainsimplegames_core/games/chess/book.dart';
import 'package:plainsimplegames_core/games/chess/bot/levels.dart';
import 'package:plainsimplegames_core/games/chess/bot/search.dart';
import 'package:plainsimplegames_core/games/chess/bot/seed.dart';
import 'package:plainsimplegames_core/games/chess/fen.dart';
import 'package:plainsimplegames_core/games/chess/move.dart';
import 'package:plainsimplegames_core/games/chess/options.dart';
import 'package:plainsimplegames_core/games/chess/pieces.dart';
import 'package:plainsimplegames_core/games/chess/state.dart';

const _bookFile = 'core/lib/games/chess/book.dart';
const _scoresFile = 'core/test/games/chess/bot/book_scores.tsv';
const _begin = '// The book starts here: tool/chess_book.dart writes it.';
const _end = '// The book ends here.';

/// Openings that are jokes: every line whose name contains one of these (any case) is left
/// out. Others that are merely bad are caught by the soundness check, or not at all.
const jokeNames = [
  'Bongcloud',
  'Potato',
  'Hammerschlag',
  'Fried Fox',
  'Drunken',
];

/// No move has more than this share of its position's weight, where there is another move:
/// three quarters, that is at most three times all the others together. It only trims the
/// extreme cases (a main move with hundreds of named lines beside one sideline), so the
/// sidelines still come up; a lower cap would turn a two-move position into a near coin toss.
const maxShare = 0.75;

/// How many centipawns below the best move of its position a book move may score (§8.6).
const maxLoss = 150;

/// Nodes the soundness search may visit per position: four times level 10's budget.
const defaultBudget = 2000000;

/// The most searches at once.
const _maxThreads = 4;

/// The plies counts whose sizes are reported.
const _sizePlies = [8, 12, null];

/// A named line: its moves (codes without flags) from the start position.
typedef Line = ({String name, List<int> moves});

/// The position keys and book moves: for each key, each move's number of lines.
typedef Counts = Map<int, Map<int, int>>;

/// The scores the soundness search gave a position: its best, and the moves it kept.
typedef Judged = ({int best, Map<int, int> kept});

/// The legal move of [board] written [san], with its flags. Check, mate and annotation marks
/// are accepted and ignored. Throws [FormatException] when no legal move is written that way,
/// or more than one.
int sanMove(Board board, String san) {
  final text = san.replaceFirst(RegExp(r'[+#!?]+$'), '');
  final legal = _legal(board);
  final List<int> found;
  if (RegExp(r'^[O0]-[O0](-[O0])?$').hasMatch(text)) {
    final long = text.length > 3;
    found = [
      for (final m in legal)
        if (m & castlingFlag != 0 && (((m >> 6) & 7) == 2) == long) m,
    ];
  } else {
    final match = RegExp(
      r'^([KQRBN])?([a-h])?([1-8])?(x)?([a-h][1-8])(?:=?([QRBN]))?$',
    ).firstMatch(text);
    if (match == null) throw FormatException('Not a SAN move: $san');
    final piece = match[1] == null ? pawn : ' PNBRQK'.indexOf(match[1]!);
    final file = match[2] == null ? null : 'abcdefgh'.indexOf(match[2]!);
    final rank = match[3] == null ? null : int.parse(match[3]!) - 1;
    final capture = match[4] != null;
    final to = squareNamed(match[5]!);
    final promotion = match[6] == null ? 0 : ' NBRQ'.indexOf(match[6]!);
    // A pawn is written with its file exactly when it captures.
    if (piece == pawn && (capture != (file != null) || rank != null)) {
      throw FormatException('Not a SAN move: $san');
    }
    found = [
      for (final m in legal)
        if (m & castlingFlag == 0 &&
            board.squares[m & 63] & 7 == piece &&
            (m >> 6) & 63 == to &&
            (m >> 12) & 7 == promotion &&
            (file == null || fileOf(m & 63) == file) &&
            (rank == null || rankOf(m & 63) == rank) &&
            capture == (board.squares[to] != empty || m & enPassantFlag != 0))
          m,
    ];
  }
  if (found.length != 1) {
    throw FormatException(
      found.isEmpty ? 'Not a legal move: $san' : 'Ambiguous move: $san',
    );
  }
  return found.single;
}

/// The legal moves of [board], with their flags.
List<int> _legal(Board board) {
  final moves = Int32List(maxMoves);
  return moves.sublist(0, board.generate(moves, 0));
}

/// The lines of the list's [files]. Throws [FormatException], naming file and line, for a
/// line that can't be read.
List<Line> readLines(Iterable<File> files) {
  final lines = <Line>[];
  for (final file in files) {
    for (final (i, row) in file.readAsLinesSync().indexed) {
      if (i == 0 && row.startsWith('eco\t')) continue;
      if (row.trim().isEmpty) continue;
      try {
        final fields = row.split('\t');
        if (fields.length < 3) throw const FormatException('Too few columns');
        final board = boardFromFen(startFen);
        final moves = <int>[];
        for (var token in fields[2].trim().split(RegExp(r'\s+'))) {
          token = token.replaceFirst(RegExp(r'^\d+\.+'), '');
          if (token.isEmpty || token == '*') continue;
          final move = sanMove(board, token);
          moves.add(move & moveCodeMask);
          board.make(move);
        }
        if (moves.isEmpty) throw const FormatException('No moves');
        lines.add((name: fields[1], moves: moves));
      } on FormatException catch (e) {
        throw FormatException('${file.path}:${i + 1}: ${e.message}');
      }
    }
  }
  return lines;
}

/// Counts the lines through each move of each position, following each line only as far as
/// [plies] (null: to its end) and as [keep] allows. A line counts once for a move, however
/// often it repeats the position.
Counts countLines(
  List<Line> lines, {
  int? plies,
  bool Function(int key, int move)? keep,
}) {
  final counts = <int, Map<int, int>>{};
  for (final line in lines) {
    final board = boardFromFen(startFen);
    final done = <(int, int)>{};
    for (final (ply, code) in line.moves.indexed) {
      if (ply == plies || !(keep?.call(board.key, code) ?? true)) break;
      if (done.add((board.key, code))) {
        final moves = counts.putIfAbsent(board.key, () => {});
        moves[code] = (moves[code] ?? 0) + 1;
      }
      board.make(board.withFlags(code));
    }
  }
  return counts;
}

/// The level 10 search of a single position, with a margin of [maxLoss], so that every move
/// within it gets a score of its own, not just a bound. Level 10 prunes, which makes those
/// scores a little less than exact but the search deeper, and depth is what finds a trap.
Judged judge(String fen, List<int> codes, int budget) {
  final full = botLevel(10);
  final level = BotLevel(
    level: full.level,
    depth: full.depth,
    budget: budget,
    overlook: full.overlook,
    seesMateInOne: full.seesMateInOne,
    margin: maxLoss,
    bookChance: full.bookChance,
    bookDepth: full.bookDepth,
    placement: full.placement,
    judgement: full.judgement,
    noise: full.noise,
    fullQuiescence: full.fullQuiescence,
    checkBonus: full.checkBonus,
    prune: full.prune,
  );
  final state = ChessState.of(boardFromFen(fen), human: ChessSide.white);
  final search = Search(state, level, BotSeed(0))..run();
  if (search.depth == 0) {
    throw StateError('A budget of $budget is too small for $fen');
  }
  return (
    best: search.bestScore,
    kept: {
      for (final s in search.scores)
        if (s.exact &&
            s.score >= search.bestScore - maxLoss &&
            codes.contains(s.move & moveCodeMask))
          s.move & moveCodeMask: s.score,
    },
  );
}

/// Judges every position of [counts] that sound moves lead to, ply by ply from the start.
Future<Map<int, Judged>> judgeAll(
  Counts counts,
  int budget, {
  void Function(String)? log,
}) async {
  final threads = min(_maxThreads, Platform.numberOfProcessors);
  final judged = <int, Judged>{};
  final start = boardFromFen(startFen);
  var frontier = {if (counts.containsKey(start.key)) start.key: fenOf(start)};
  while (frontier.isNotEmpty) {
    final positions = [
      for (final MapEntry(:key, value: fen) in frontier.entries)
        (key: key, fen: fen, codes: counts[key]!.keys.toList()..sort()),
    ];
    final chunks = await Future.wait([
      for (var t = 0; t < threads; t++)
        _judgeChunk([
          for (var i = t; i < positions.length; i += threads)
            (fen: positions[i].fen, codes: positions[i].codes),
        ], budget),
    ]);
    final next = <int, String>{};
    for (var i = 0; i < positions.length; i++) {
      final (:key, :fen, codes: _) = positions[i];
      final result = chunks[i % threads][i ~/ threads];
      judged[key] = result;
      final board = boardFromFen(fen);
      for (final code in result.kept.keys.toList()..sort()) {
        board.make(board.withFlags(code));
        if (counts.containsKey(board.key) && !judged.containsKey(board.key)) {
          next[board.key] = fenOf(board);
        }
        board.unmake();
      }
    }
    next.removeWhere((key, _) => judged.containsKey(key));
    frontier = next;
    log?.call('judged ${judged.length} positions');
  }
  return judged;
}

Future<List<Judged>> _judgeChunk(
  List<({String fen, List<int> codes})> positions,
  int budget,
) => Isolate.run(
  () => [for (final p in positions) judge(p.fen, p.codes, budget)],
);

/// The weights of a position's moves as indexes into [bookWeights], from their numbers of
/// lines, with no move above [maxShare].
List<int> weightIndexes(List<int> lines) {
  final top = lines.reduce(max);
  final scale = top > bookWeights.last ? bookWeights.last / top : 1.0;
  int nearest(double value) {
    var best = 0;
    for (var i = 1; i < bookWeights.length; i++) {
      if ((bookWeights[i] - value).abs() < (bookWeights[best] - value).abs()) {
        best = i;
      }
    }
    return best;
  }

  final indexes = [for (final n in lines) nearest(n * scale)];
  if (indexes.length < 2) return indexes;
  final first = indexes.indexOf(indexes.reduce(max));
  var others = 0;
  for (var i = 0; i < indexes.length; i++) {
    if (i != first) others += bookWeights[indexes[i]];
  }
  while (bookWeights[indexes[first]] > others * maxShare / (1 - maxShare)) {
    indexes[first]--;
  }
  return indexes;
}

/// The book string of [counts] (the encoding of book.dart), the heaviest move of each
/// position first.
String encodeBook(Counts counts) {
  final out = StringBuffer();
  final board = boardFromFen(startFen);
  if (!counts.containsKey(board.key)) return '';
  final seen = {board.key};
  void write() {
    final legal = [for (final m in _legal(board)) m & moveCodeMask]..sort();
    final moves = counts[board.key]!;
    final codes = moves.keys.toList()
      ..sort((a, b) => moves[a] != moves[b] ? moves[b]! - moves[a]! : a - b);
    final weights = weightIndexes([for (final c in codes) moves[c]!]);
    for (var i = 0; i < codes.length; i++) {
      final index = legal.indexOf(codes[i]);
      if (index < 0 || index >= bookAlphabet.length) {
        throw StateError('Move ${codes[i]} has no character: index $index');
      }
      out.write(bookAlphabet[index]);
      board.make(board.withFlags(codes[i]));
      final children = counts.containsKey(board.key);
      final more = i + 1 < codes.length;
      out.write(
        bookAlphabet[weights[i] * 4 + (more ? 2 : 0) + (children ? 1 : 0)],
      );
      if (seen.add(board.key) && children) write();
      board.unmake();
    }
  }

  write();
  return '$out';
}

/// The lines of source between the markers.
String bookSource(String data, {required int lines, required Counts counts}) {
  final moves = counts.values.fold(0, (sum, m) => sum + m.length);
  final out = StringBuffer(
    '$_begin\n'
    '// $lines named lines: ${counts.length} positions, $moves moves.\n',
  );
  if (data.isEmpty) {
    out.write("const _book = '';\n");
  } else {
    const width = 72;
    out.write('const _book =\n');
    for (var i = 0; i < data.length; i += width) {
      final part = data.substring(i, min(i + width, data.length));
      out.write("    '$part'${i + width >= data.length ? ';' : ''}\n");
    }
  }
  return '$out';
}

/// The scores file: per position of [counts], in the order of its key, `key best move:score …`.
String scoresText(Counts counts, Map<int, Judged> judged) {
  final out = StringBuffer(
    '# Made by tool/chess_book.dart: per book position its key, the best score there and each\n'
    '# book move (code:score), in centipawns for the side to move.\n',
  );
  for (final key in counts.keys.toList()..sort()) {
    final (:best, :kept) = judged[key]!;
    final moves = counts[key]!.keys.toList()..sort();
    out.writeln([key, best, for (final m in moves) '$m:${kept[m]}'].join('\t'));
  }
  return '$out';
}

/// Makes the book from the five files in [input] and writes it into [book] (between its
/// markers) and [scores]; [log] gets the report.
Future<void> makeBook({
  required Directory input,
  required File book,
  required File scores,
  required void Function(String) log,
  int? plies,
  int budget = defaultBudget,
}) async {
  final all = readLines([
    for (final letter in 'abcde'.split('')) File('${input.path}/$letter.tsv'),
  ]);
  log('lines read: ${all.length}');

  final used = <String>{};
  final lines = <Line>[];
  for (final line in all) {
    final name = line.name.toLowerCase();
    final joke = jokeNames.where((j) => name.contains(j.toLowerCase()));
    if (joke.isEmpty) {
      lines.add(line);
    } else {
      used.addAll(joke);
      log('dropped as a joke: ${line.name}');
    }
  }
  for (final joke in jokeNames.where((j) => !used.contains(j))) {
    log('note: no line is named "$joke"');
  }

  // Everything is judged once; shorter books only use a part of it.
  final judged = await judgeAll(countLines(lines), budget, log: log);
  bool sound(int key, int move) => judged[key]?.kept.containsKey(move) ?? false;
  for (final line in lines) {
    final board = boardFromFen(startFen);
    for (final (ply, code) in line.moves.indexed) {
      if (!sound(board.key, code)) {
        final move = ChessMove.decode(code)!;
        log(
          'dropped as unsound: ${line.name}, from ply ${ply + 1} '
          '(${squareName(move.from)}${squareName(move.to)})',
        );
        break;
      }
      board.make(board.withFlags(code));
    }
  }

  String? written;
  for (final n in {..._sizePlies, plies}) {
    final counts = countLines(lines, plies: n, keep: sound);
    final data = encodeBook(counts);
    final source = bookSource(data, lines: lines.length, counts: counts);
    final moves = counts.values.fold(0, (sum, m) => sum + m.length);
    log(
      '${n == null ? 'all plies' : 'up to $n plies'}: ${counts.length} positions, '
      '$moves moves, string ${data.length} bytes, source ${source.length} bytes',
    );
    if (n == plies) {
      written = source;
      scores.writeAsStringSync(scoresText(counts, judged));
    }
  }

  final source = book.readAsStringSync();
  final start = source.indexOf(_begin);
  final end = source.indexOf(_end);
  if (start < 0 || end < start) {
    throw StateError('${book.path} has no book markers');
  }
  book.writeAsStringSync(source.replaceRange(start, end, written!));
  log('wrote ${book.path} and ${scores.path}');
}

Future<void> main(List<String> args) async {
  String? dir;
  int? plies;
  var budget = defaultBudget;
  for (final arg in args) {
    if (arg.startsWith('--plies=')) {
      plies = int.parse(arg.substring(8));
    } else if (arg.startsWith('--budget=')) {
      budget = int.parse(arg.substring(9));
    } else {
      dir = arg;
    }
  }
  if (dir == null) {
    stderr.writeln(
      'usage: dart run tool/chess_book.dart DIR [--plies=N] [--budget=NODES]',
    );
    exit(64);
  }
  try {
    await makeBook(
      input: Directory(dir),
      book: File(_bookFile),
      scores: File(_scoresFile),
      plies: plies,
      budget: budget,
      log: stdout.writeln,
    );
  } on FormatException catch (e) {
    stderr.writeln(e.message);
    exit(1);
  }
}
