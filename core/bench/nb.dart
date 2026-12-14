import 'package:plainsimplegames_core/games/chess/board.dart';
import 'package:plainsimplegames_core/games/chess/bot/bot.dart';
import 'package:plainsimplegames_core/games/chess/bot/levels.dart';
import 'package:plainsimplegames_core/games/chess/bot/opening.dart';
import 'package:plainsimplegames_core/games/chess/bot/search.dart';
import 'package:plainsimplegames_core/games/chess/bot/seed.dart';
import 'package:plainsimplegames_core/games/chess/fen.dart';
import 'package:plainsimplegames_core/games/chess/state.dart';

String u(int m) => '${squareName(m & 63)}${squareName((m >> 6) & 63)}';
void main(List<String> a) {
  final s = ChessState.of(boardFromFen(a[0]), human: null);
  for (var level = 5; level <= 9; level++) {
    final sw = Stopwatch()..start();
    final moves = <String>{};
    for (var seed = 0; seed < int.parse(a[1]); seed++) {
      final t = botThink(s, level: level, seed: seed, book: LineBook(const []));
      final ref = Search(s, botLevel(level), BotSeed(seed)).fullWindowScores(t.depth);
      final best = ref.map((r) => r.score).reduce((x, y) => x > y ? x : y);
      final played = ref.firstWhere((r) => r.move & moveCodeMask == t.move.code).score;
      moves.add(u(t.move.code));
      if (played < best - botLevel(level).margin) print('OUTSIDE');
    }
    print('L$level ${sw.elapsedMilliseconds} ms moves $moves');
  }
}
