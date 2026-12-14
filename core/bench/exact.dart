// Not committed: checks that run()'s exact root scores equal full-window searches.
import 'package:plainsimplegames_core/engine/rules.dart';
import 'package:plainsimplegames_core/games/chess/board.dart';
import 'package:plainsimplegames_core/games/chess/bot/bot.dart';
import 'package:plainsimplegames_core/games/chess/bot/levels.dart';
import 'package:plainsimplegames_core/games/chess/bot/search.dart';
import 'package:plainsimplegames_core/games/chess/bot/seed.dart';
import 'package:plainsimplegames_core/games/chess/fen.dart';
import 'package:plainsimplegames_core/games/chess/options.dart';
import 'package:plainsimplegames_core/games/chess/rules.dart';
import 'package:plainsimplegames_core/games/chess/state.dart';

const rules = ChessRules();
String u(int m) => '${squareName(m & 63)}${squareName((m >> 6) & 63)}';

void main(List<String> args) {
  final levels = args[0].split(',').map(int.parse).toList();
  final games = int.parse(args[1]);
  var checked = 0, bad = 0, picksOutside = 0;
  for (var g = 0; g < games; g++) {
    final opts = ChessOptions(opponent: ChessOpponent.two, level: 3, side: ChessSidePick.white);
    var s = rules.start(opts, rules.deal(opts, 0));
    while (rules.outcome(s) == Outcome.playing && s.ply < 80) {
      final level = levels[(s.ply + g) % levels.length];
      final seed = 77 + g;
      final t = botThink(s, level: level, seed: seed);
      if (t.source == BotSource.search && s.ply % 3 == 0) {
        final ref = Search(s, botLevel(level), BotSeed(seed)).fullWindowScores(t.depth);
        final refBy = {for (final r in ref) r.move & moveCodeMask: r.score};
        for (final r in t.scores) {
          if (!r.exact) {
            if (refBy[r.move & moveCodeMask]! > r.score) { bad++; print('bound broken L$level ${fenOf(s.toBoard())} ${u(r.move)} ${r.score} vs ${refBy[r.move & moveCodeMask]}'); }
            continue;
          }
          checked++;
          if (refBy[r.move & moveCodeMask] != r.score) {
            bad++;
            print('L$level ply ${s.ply} ${fenOf(s.toBoard())} last ${s.lastMove == null ? '-' : u(s.lastMove!.code)}: ${u(r.move)} run ${r.score} full ${refBy[r.move & moveCodeMask]}');
          }
        }
        final best = ref.map((r) => r.score).reduce((a, b) => a > b ? a : b);
        final played = refBy[t.move.code]!;
        if (played < best - botLevel(level).margin) {
          picksOutside++;
          print('pick outside L$level: played $played best $best');
        }
      }
      s = rules.apply(s, t.move);
    }
  }
  print('checked $checked exact scores, $bad mismatches, $picksOutside picks outside');
}
