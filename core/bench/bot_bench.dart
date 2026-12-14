// Not committed: measures the bot's speed per level.
import 'package:plainsimplegames_core/games/chess/bot/bot.dart';
import 'package:plainsimplegames_core/games/chess/bot/opening.dart';
import 'package:plainsimplegames_core/games/chess/fen.dart';
import 'package:plainsimplegames_core/games/chess/state.dart';

const fens = [
  'r1bqkb1r/pppp1ppp/2n2n2/4p3/2B1P3/5N2/PPPP1PPP/RNBQK2R w KQkq - 4 4',
  'r2q1rk1/pp2bppp/2n1pn2/2pp4/3P1B2/2PBPN2/PP1N1PPP/R2QK2R w KQ - 0 9',
  'r1bq1rk1/pp3ppp/2nbpn2/3p4/2PP4/2N1PN2/PP3PPP/R1BQKB1R w KQ - 0 8',
  '2r2rk1/1bqnbppp/p2ppn2/1p6/3NP3/1BN1BP2/PPPQ2PP/2KR3R w - - 0 13',
  '8/5pk1/6p1/3R4/7P/6P1/r4PK1/8 w - - 0 40',
  'r4rk1/1pp1qppp/p1np1n2/2b1p1B1/2B1P1b1/P1NP1N2/1PP1QPPP/R4RK1 w - - 0 10',
];

void main(List<String> args) {
  final empty = LineBook(const []);
  final levels = args.isEmpty ? [for (var l = 1; l <= 10; l++) l] : args.map(int.parse).toList();
  // Warm up.
  for (final f in fens) {
    botThink(ChessState.of(boardFromFen(f), human: null), level: 5, seed: 1, book: empty);
  }
  for (final level in levels) {
    var nodes = 0;
    var micros = 0;
    var maxMs = 0;
    final depths = <int>[];
    for (final f in fens) {
      for (final seed in [1, 2]) {
        final s = ChessState.of(boardFromFen(f), human: null);
        final sw = Stopwatch()..start();
        final t = botThink(s, level: level, seed: seed, book: empty);
        sw.stop();
        nodes += t.nodes;
        micros += sw.elapsedMicroseconds;
        if (sw.elapsedMilliseconds > maxMs) maxMs = sw.elapsedMilliseconds;
        depths.add(t.depth);
      }
    }
    final n = fens.length * 2;
    print('level $level: avg ${(micros / n / 1000).toStringAsFixed(0)} ms, max $maxMs ms, '
        'avg nodes ${nodes ~/ n}, ${(nodes / micros * 1000).toStringAsFixed(0)} knodes/s, depths $depths');
  }
}
