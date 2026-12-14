import 'package:plainsimplegames_core/games/chess/bot/levels.dart';
import 'package:plainsimplegames_core/games/chess/bot/search.dart';
import 'package:plainsimplegames_core/games/chess/bot/seed.dart';
import 'package:plainsimplegames_core/games/chess/fen.dart';
import 'package:plainsimplegames_core/games/chess/state.dart';

String u(int m) => '${squareName(m & 63)}${squareName((m >> 6) & 63)}';
void main(List<String> a) {
  if (a.length > 3) { runIt(a[0], int.parse(a[1])); return; }
  final s = ChessState.of(boardFromFen(a[0]), human: null);
  final level = botLevel(int.parse(a[1]));
  for (var d = 1; d <= int.parse(a[2]); d++) {
    final search = Search(s, level, BotSeed(0));
    final sc = search.fullWindowScores(d)..sort((x, y) => y.score.compareTo(x.score));
    print('depth $d nodes ${search.nodes}: ${sc.take(6).map((r) => '${u(r.move)}:${r.score}').join(' ')}');
  }
}

void runIt(String fen, int level) {
  final s = ChessState.of(boardFromFen(fen), human: null);
  final search = Search(s, botLevel(level), BotSeed(0))..run();
  print('run L$level depth ${search.depth} nodes ${search.nodes}: ${search.scores.take(8).map((r) => '${u(r.move)}:${r.score}${r.exact ? '' : '?'}').join(' ')}');
}
