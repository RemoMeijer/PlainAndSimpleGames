// Not committed: what the bot plays in one position.
import 'package:plainsimplegames_core/games/chess/bot/bot.dart';
import 'package:plainsimplegames_core/games/chess/bot/opening.dart';
import 'package:plainsimplegames_core/games/chess/fen.dart';
import 'package:plainsimplegames_core/games/chess/move.dart';
import 'package:plainsimplegames_core/games/chess/rules.dart';
import 'package:plainsimplegames_core/games/chess/state.dart';

String u(int m) => '${squareName(m & 63)}${squareName((m >> 6) & 63)}';
const rules = ChessRules();

void main(List<String> args) {
  final fen = args[0];
  final levels = args[2].split(',').map(int.parse);
  final seeds = args.length > 3 ? int.parse(args[3]) : 20;
  var s = ChessState.of(boardFromFen(fen), human: null);
  for (final m in args[1].split(' ').where((m) => m.isNotEmpty && m != '-')) {
    final mv = ChessMove(squareNamed(m.substring(0, 2)), squareNamed(m.substring(2, 4)));
    if (!rules.isLegal(s, mv)) throw 'illegal $m';
    s = rules.apply(s, mv);
  }
  for (final level in levels) {
    final counts = <String, int>{};
    final sw = Stopwatch()..start();
    for (var seed = 0; seed < seeds; seed++) {
      final t = botThink(s, level: level, seed: seed, book: LineBook(const []));
      final k = u(t.move.code);
      counts[k] = (counts[k] ?? 0) + 1;
      if (seed < 1) {
        print('L$level seed $seed: ${u(t.move.code)} depth ${t.depth} nodes ${t.nodes} score ${t.score}');
        print('   ${t.scores.take(10).map((r) => '${u(r.move)}:${r.score}${r.exact ? '' : '?'}').join(' ')}');
      }
    }
    print('L$level $counts ${sw.elapsedMilliseconds} ms');
  }
}
