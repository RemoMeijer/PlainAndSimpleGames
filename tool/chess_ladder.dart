// Plays the chess bot against itself to check that each level beats the one below
// (docs/games/chess.md §8.8 and §13). Run from the repo root; compiled, it is several times
// faster than `dart run`:
//
//   dart compile exe tool/chess_ladder.dart -o /tmp/ladder
//   /tmp/ladder                      every pair 1–2 … 9–10, 200 games each (takes hours)
//   /tmp/ladder --a 3 --b 5          one pair
//
//   --games N   games per pair (200)      --seed N   the games' seed (1)
//   --jobs N    games at the same time (4)
//
// Colours alternate and every seed comes from --seed, so the same arguments give the same
// games (only the times differ). A game is drawn after 300 plies.
//
// Each pair prints the higher level's score with wins, draws and losses; the Elo difference
// that score means, with its 95 % margin; how the games ended; and per level how often per 100
// moves it put a piece where it was then taken for nothing (see [takenForNothing]; the sheet
// wants 0). The sheet's aim for the score is 64–70 %; adjacent pairs outside it are marked.
//
// To compare two builds of the bot (say, two sets of weights), build tool/chess_player.dart in
// each and give both:
//
//   /tmp/ladder --a-exe /tmp/player-old --b-exe /tmp/player-new --level 10
//
// The score is then B's. Here the variety comes from the first moves: each of N/2 openings of
// 4–6 plies, played by levels 3–5 of this program's bot, is played once with each colour,
// with the same seed for a colour in both games. The margin is worked out over those pairs of
// games, so two identical builds score exactly 50 %.
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'dart:math';
import 'dart:typed_data';

import 'package:plainsimplegames_core/engine/rng.dart';
import 'package:plainsimplegames_core/engine/rules.dart';
import 'package:plainsimplegames_core/games/chess/board.dart';
import 'package:plainsimplegames_core/games/chess/bot/bot.dart';
import 'package:plainsimplegames_core/games/chess/move.dart';
import 'package:plainsimplegames_core/games/chess/options.dart';
import 'package:plainsimplegames_core/games/chess/pieces.dart';
import 'package:plainsimplegames_core/games/chess/rules.dart';
import 'package:plainsimplegames_core/games/chess/state.dart';

import 'chess_player.dart';

const _rules = ChessRules();

/// A game still going after this many plies is drawn.
const maxPlies = 300;

/// What the pieces are worth, by piece type, for [takenForNothing].
const _values = [0, 100, 320, 330, 500, 900, 0];

// Arguments.

const usage =
    'usage: chess_ladder [--a N --b N] [--games N] [--seed N] [--jobs N]\n'
    '       chess_ladder --a-exe PATH --b-exe PATH [--level N] [--games N] [--seed N] '
    '[--jobs N]';

/// What the command line asks for.
final class LadderArgs {
  const LadderArgs({
    required this.pairs,
    required this.games,
    required this.seed,
    required this.jobs,
    this.aExe,
    this.bExe,
  });

  /// The levels (A, B) of each match; with two programs, one pair of equal levels.
  final List<(int, int)> pairs;
  final int games;
  final int seed;
  final int jobs;

  /// The two player programs, or null when the levels play each other.
  final String? aExe;
  final String? bExe;

  bool get comparesBuilds => aExe != null;
}

/// Reads the command line. Throws [FormatException] for anything [usage] doesn't allow.
LadderArgs parseArgs(List<String> args) {
  const names = {
    '--a',
    '--b',
    '--a-exe',
    '--b-exe',
    '--level',
    '--games',
    '--seed',
    '--jobs',
  };
  final given = <String, String>{};
  for (var i = 0; i < args.length; i += 2) {
    final name = args[i];
    if (!names.contains(name)) throw FormatException('Unknown: $name');
    if (i + 1 >= args.length) throw FormatException('$name needs a value');
    if (given.containsKey(name)) throw FormatException('$name given twice');
    given[name] = args[i + 1];
  }

  int number(String name, int fallback, int low, int high) {
    final text = given[name];
    if (text == null) return fallback;
    final value = int.tryParse(text);
    if (value == null || value < low || value > high) {
      throw FormatException('$name is a number from $low to $high');
    }
    return value;
  }

  bool both(String x, String y) {
    if (given.containsKey(x) != given.containsKey(y)) {
      throw FormatException('$x and $y go together');
    }
    return given.containsKey(x);
  }

  final onePair = both('--a', '--b');
  final programs = both('--a-exe', '--b-exe');
  if (programs && onePair) {
    throw const FormatException('Two programs play at --level, not --a, --b');
  }
  if (!programs && given.containsKey('--level')) {
    throw const FormatException('--level is for --a-exe and --b-exe');
  }

  final games = number('--games', 200, 1, 1000000);
  if (programs && games.isOdd) {
    throw const FormatException('Two programs need an even number of games');
  }
  int level(String name) => number(name, maxLevel, minLevel, maxLevel);
  return LadderArgs(
    pairs: programs
        ? [(level('--level'), level('--level'))]
        : onePair
        ? [(level('--a'), level('--b'))]
        : [for (var l = minLevel; l < maxLevel; l++) (l, l + 1)],
    games: games,
    seed: number('--seed', 1, 0, seedCount - 1),
    jobs: number('--jobs', 4, 1, 256),
    aExe: given['--a-exe'],
    bExe: given['--b-exe'],
  );
}

// Score and Elo.

/// The Elo difference at which the expected score is [score]; infinite at 0 and 1.
double eloOf(double score) => score <= 0
    ? double.negativeInfinity
    : score >= 1
    ? double.infinity
    : 400 * log(score / (1 - score)) / ln10;

/// The mean of [scores] (each 0–1, independent of each other), the Elo difference it means and
/// half the width of its 95 % interval in Elo, infinite when the interval reaches 0 or 1.
({double score, double elo, double margin}) rate(List<double> scores) {
  final n = scores.length;
  final mean = scores.fold(0.0, (sum, s) => sum + s) / n;
  var margin = double.infinity;
  if (n > 1) {
    final variance =
        scores.fold(0.0, (sum, s) => sum + (s - mean) * (s - mean)) / (n - 1);
    final half = 1.96 * sqrt(variance / n);
    if (mean - half > 0 && mean + half < 1) {
      margin = (eloOf(mean + half) - eloOf(mean - half)) / 2;
    }
  }
  return (score: mean, elo: eloOf(mean), margin: margin);
}

// Pieces taken for nothing.

/// The most the side to move can win by capturing on [square], both sides capturing with
/// their cheapest piece first and stopping when it pays no more (a static exchange over legal
/// moves).
int exchange(Board board, int square) {
  final moves = Int32List(256);
  final n = board.generate(moves, 0);
  int? best;
  var bestCost = 1 << 30;
  for (var i = 0; i < n; i++) {
    final move = moves[i];
    if ((move >> 6) & 63 != square) continue;
    final type = board.squares[move & 63] & 7;
    // The king goes last; of the promotions, the queen.
    final cost = (type == king ? 10000 : _values[type]) - ((move >> 12) & 7);
    if (cost < bestCost) {
      bestCost = cost;
      best = move;
    }
  }
  if (best == null) return 0;
  final promotion = (best >> 12) & 7;
  var gain = _values[board.squares[square] & 7];
  if (promotion != 0) gain += _values[promotion + 1] - _values[pawn];
  board.make(best);
  gain -= exchange(board, square);
  board.unmake();
  return max(gain, 0);
}

/// Whether [move], played in [state], lost its piece for nothing: [reply] takes that piece,
/// and after the best exchange on the square the mover is at least a pawn's worth of material
/// behind where it was before [move] (so a bishop for a knight is a trade, not a loss).
bool takenForNothing(ChessState state, ChessMove move, ChessMove reply) {
  final board = state.toBoard();
  final white = board.whiteToMove;
  int material() {
    var sum = 0;
    for (final piece in board.squares) {
      if (piece == empty) continue;
      sum += ((piece & black) == 0) == white
          ? _values[piece & 7]
          : -_values[piece & 7];
    }
    return sum;
  }

  final before = material();
  board.make(board.withFlags(move.code));
  final flagged = board.withFlags(reply.code);
  final takes = reply.to == move.to
      ? board.squares[reply.to] != empty
      : flagged & enPassantFlag != 0 && (reply.to - move.to).abs() == 8;
  if (!takes) return false;
  board.make(flagged);
  return material() + exchange(board, reply.to) - before <= -_values[pawn];
}

// Games.

/// One game to play: who has White and what each side is.
typedef GameTask = ({
  List<String> opening,
  bool aIsWhite,
  int levelA,
  int levelB,
  int seedA,
  int seedB,
  String? aExe,
  String? bExe,
});

/// A played game: A's score, all its moves, how it ended (null: [maxPlies]), and for A and B
/// the moves chosen and how many of them lost the piece for nothing.
typedef GameResult = ({
  double scoreA,
  List<String> moves,
  ChessEnd? end,
  List<int> chosen,
  List<int> hung,
  int milliseconds,
});

/// A player program and its answers, one line per request.
final class _Player {
  _Player._(this._process, this._lines);

  static Future<_Player> start(String path) async {
    final process = await Process.start(path, const []);
    process.stderr.listen(stderr.add);
    final lines = process.stdout
        .transform(utf8.decoder)
        .transform(const LineSplitter());
    return _Player._(process, StreamIterator(lines));
  }

  final Process _process;
  final StreamIterator<String> _lines;

  Future<String> ask(String request) async {
    _process.stdin.writeln(request);
    if (!await _lines.moveNext()) {
      throw StateError('a player program stopped at: $request');
    }
    return _lines.current;
  }

  Future<void> stop() async {
    await _process.stdin.close();
    await _process.exitCode;
  }
}

Future<GameResult> playGame(GameTask task) async {
  final watch = Stopwatch()..start();
  final players = [
    if (task.aExe case final path?) await _Player.start(path),
    if (task.bExe case final path?) await _Player.start(path),
  ];
  var state = startState();
  final moves = <String>[];
  for (final uci in task.opening) {
    state = _rules.apply(state, moveOf(state, uci));
    moves.add(uci);
  }
  final chosen = [0, 0];
  final hung = [0, 0];
  // The last move a player chose, to judge once the reply is known.
  (ChessState, ChessMove, int)? last;
  while (_rules.outcome(state) == Outcome.playing && state.ply < maxPlies) {
    final side = state.whiteToMove == task.aIsWhite ? 0 : 1;
    final level = side == 0 ? task.levelA : task.levelB;
    final seed = side == 0 ? task.seedA : task.seedB;
    final move = players.isEmpty
        ? botMove(state, level: level, seed: seed)
        : moveOf(
            state,
            await players[side].ask('$level $seed ${moves.join(' ')}'),
          );
    if (last case (final before, final previous, final mover)
        when takenForNothing(before, previous, move)) {
      hung[mover]++;
    }
    last = (state, move, side);
    chosen[side]++;
    moves.add(uciOf(move));
    state = _rules.apply(state, move);
  }
  for (final player in players) {
    await player.stop();
  }
  final end = _rules.ending(state);
  final aMated = state.whiteToMove == task.aIsWhite;
  return (
    scoreA: end != ChessEnd.checkmate
        ? 0.5
        : aMated
        ? 0.0
        : 1.0,
    moves: moves,
    end: end,
    chosen: chosen,
    hung: hung,
    milliseconds: watch.elapsedMilliseconds,
  );
}

/// [count] different openings of 4–6 plies, each played by one of levels 3–5 (fewer
/// different ones only if the bot can't make that many).
List<List<String>> openings(int count, Rng rng) {
  final found = <String, List<String>>{};
  final spare = <List<String>>[];
  for (var tries = 0; found.length < count && tries < 20 * count; tries++) {
    final plies = 4 + rng.nextInt(3);
    final level = 3 + rng.nextInt(3);
    final seed = rng.nextUint32();
    var state = startState();
    final moves = <String>[];
    for (var i = 0; i < plies; i++) {
      final move = botMove(state, level: level, seed: seed);
      moves.add(uciOf(move));
      state = _rules.apply(state, move);
    }
    if (found.containsKey(moves.join(' '))) {
      spare.add(moves);
    } else {
      found[moves.join(' ')] = moves;
    }
  }
  return [...found.values, ...spare].take(count).toList();
}

/// The games of the match of levels [a] and [b]. They depend on the seed and the pair only.
List<GameTask> tasksFor(LadderArgs args, int a, int b) {
  final rng = Rng((args.seed + 1000003 * a + 65599 * b) % seedCount);
  GameTask task(List<String> opening, bool aIsWhite, int seedA, int seedB) => (
    opening: opening,
    aIsWhite: aIsWhite,
    levelA: a,
    levelB: b,
    seedA: seedA,
    seedB: seedB,
    aExe: args.aExe,
    bExe: args.bExe,
  );
  if (!args.comparesBuilds) {
    return [
      for (var g = 0; g < args.games; g++)
        task(const [], g.isEven, rng.nextUint32(), rng.nextUint32()),
    ];
  }
  return [
    for (final opening in openings(args.games ~/ 2, rng))
      ...() {
        final white = rng.nextUint32();
        final black = rng.nextUint32();
        return [
          task(opening, true, white, black),
          task(opening, false, black, white),
        ];
      }(),
  ];
}

Future<GameResult> _inIsolate(GameTask task) =>
    Isolate.run(() => playGame(task));

Future<List<GameResult>> _playAll(List<GameTask> tasks, int jobs) async {
  final results = List<GameResult?>.filled(tasks.length, null);
  var next = 0;
  Future<void> work() async {
    while (next < tasks.length) {
      final i = next++;
      results[i] = await _inIsolate(tasks[i]);
    }
  }

  await Future.wait([for (var j = 0; j < jobs; j++) work()]);
  return results.cast<GameResult>();
}

/// The lines printed for the match of levels [a] and [b]. The score is the higher level's,
/// B's when they are equal.
String report(LadderArgs args, int a, int b, List<GameResult> results) {
  final forA = a > b;
  final scores = [for (final r in results) forA ? r.scoreA : 1 - r.scoreA];
  final rating = rate(
    args.comparesBuilds
        ? [
            for (var i = 0; i + 1 < scores.length; i += 2)
              (scores[i] + scores[i + 1]) / 2,
          ]
        : scores,
  );
  final percent = 100 * rating.score;

  final String title;
  final List<String> names;
  if (args.comparesBuilds) {
    title = 'level $a, B against A: B';
    names = ['A', 'B'];
  } else {
    title = '$a–$b: level ${max(a, b)}';
    names = ['L$a', 'L$b'];
  }
  final aim = (a - b).abs() != 1 || args.comparesBuilds
      ? ''
      : percent >= 64 && percent <= 70
      ? '  [in 64–70 %]'
      : '  [OUTSIDE 64–70 %]';
  String number(double x) => x.isFinite
      ? x.round().toString()
      : x > 0
      ? '∞'
      : '-∞';

  final ends = <String, int>{};
  for (final r in results) {
    final end = r.end?.name ?? 'plyCap';
    ends[end] = (ends[end] ?? 0) + 1;
  }
  final hung = [
    for (var side = 0; side < 2; side++)
      () {
        final lost = results.fold(0, (sum, r) => sum + r.hung[side]);
        final moves = results.fold(0, (sum, r) => sum + r.chosen[side]);
        final rate = moves == 0 ? 0.0 : 100 * lost / moves;
        return '${names[side]} ${rate.toStringAsFixed(2)} ($lost of $moves)';
      }(),
  ];
  final plies = results.fold(0, (sum, r) => sum + r.moves.length);
  final distinct = {for (final r in results) r.moves.join(' ')}.length;
  final time = results.fold(0, (sum, r) => sum + r.milliseconds);

  return [
    '$title scores ${percent.toStringAsFixed(1)} % '
        '(+${scores.where((s) => s == 1).length} '
        '=${scores.where((s) => s == 0.5).length} '
        '−${scores.where((s) => s == 0).length})  '
        'Elo ${rating.elo > 0 ? '+' : ''}${number(rating.elo)} '
        '±${number(rating.margin)}$aim',
    '  ${results.length} games, $distinct distinct; '
        'average ${(plies / results.length).round()} plies; '
        'ends: ${ends.entries.map((e) => '${e.key} ${e.value}').join(', ')}',
    '  taken for nothing per 100 moves: ${hung.join(', ')}',
    '  ${(time / results.length / 1000).toStringAsFixed(2)} s per game',
  ].join('\n');
}

Future<void> main(List<String> arguments) async {
  final LadderArgs args;
  try {
    args = parseArgs(arguments);
  } on FormatException catch (e) {
    stderr.writeln('${e.message}\n$usage');
    exitCode = 64;
    return;
  }
  for (final (a, b) in args.pairs) {
    final watch = Stopwatch()..start();
    final results = await _playAll(tasksFor(args, a, b), args.jobs);
    stdout
      ..writeln(report(args, a, b, results))
      ..writeln('  ${watch.elapsed.inSeconds} s for the pair');
  }
}
