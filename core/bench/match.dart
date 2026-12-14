// Not committed: plays the bot against itself at two levels.
import 'package:plainsimplegames_core/engine/rules.dart';
import 'package:plainsimplegames_core/games/chess/bot/bot.dart';
import 'package:plainsimplegames_core/games/chess/deal.dart';
import 'package:plainsimplegames_core/games/chess/options.dart';
import 'package:plainsimplegames_core/games/chess/rules.dart';
import 'package:plainsimplegames_core/games/chess/state.dart';
import 'package:plainsimplegames_core/games/chess/board.dart';
import 'package:plainsimplegames_core/games/chess/fen.dart';
import 'dart:typed_data';

/// Gain for the side to move from capturing on [t] optimally (may stop), by least valuable
/// attacker first.
int see(Board b, int t) {
  final moves = Int32List(256);
  final n = b.generate(moves, 0);
  var best = -1;
  var bestValue = 1 << 20;
  for (var i = 0; i < n; i++) {
    final m = moves[i];
    if ((m >> 6) & 63 != t) continue;
    final v = values[b.squares[m & 63] & 7] + ((m >> 12) & 7 != 0 ? 800 : 0);
    final vv = (b.squares[m & 63] & 7) == 6 ? 10000 : v;
    if (vv < bestValue) { bestValue = vv; best = m; }
  }
  if (best < 0) return 0;
  final captured = values[b.squares[t] & 7];
  b.make(best);
  final gain = captured - see(b, t);
  b.unmake();
  return gain > 0 ? gain : 0;
}


const rules = ChessRules();
const values = [0, 100, 320, 330, 500, 900, 0, 0];

int material(ChessState s, bool white) {
  var m = 0;
  for (final p in s.board) {
    if (p == 0) continue;
    m += ((p < 8) == white ? 1 : -1) * values[p & 7];
  }
  return m;
}

void main(List<String> args) {
  final a = int.parse(args[0]);
  final b = int.parse(args[1]);
  final games = int.parse(args[2]);
  var aScore = 0.0;
  var plies = 0;
  var hung = [0, 0];
  final sw = Stopwatch()..start();
  for (var g = 0; g < games; g++) {
    final aWhite = g.isEven;
    final opts = ChessOptions(opponent: ChessOpponent.two, level: 3, side: ChessSidePick.white);
    var s = rules.start(opts, rules.deal(opts, 0));
    final seeds = [1000 + g * 7, 2000 + g * 13];
    while (rules.outcome(s) == Outcome.playing && s.ply < 300) {
      final white = s.whiteToMove;
      final level = white == aWhite ? a : b;
      final seed = white == aWhite ? seeds[0] : seeds[1];
      final before = material(s, white);
      final m = botMove(s, level: level, seed: seed);
      final t = rules.apply(s, m);
      // Ladder metric: the just-moved piece taken next move, and the mover down after its reply.
      if (rules.outcome(t) == Outcome.playing) {
        final r = botMove(t, level: white == aWhite ? b : a, seed: white == aWhite ? seeds[1] : seeds[0]);
        if (r.to == m.to) {
          final u = rules.apply(t, r);
          final ub = u.toBoard();
          final net = material(u, white) + see(ub, m.to) - before;
          if (net < 0) {
            hung[white == aWhite ? 0 : 1]++;
            if (args.length > 3) print('  hung L$level: ${fenOf(s.toBoard())} last ${s.lastMove == null ? '-' : squareName(s.lastMove!.from) + squareName(s.lastMove!.to)} move ${squareName(m.from)}${squareName(m.to)} reply ${squareName(r.from)}${squareName(r.to)} net $net');
          }
        }
      }
      s = t;
    }
    plies += s.ply;
    final end = rules.ending(s);
    double res;
    if (end == ChessEnd.checkmate) {
      res = (s.whiteToMove != aWhite) ? 1 : 0;
    } else {
      res = 0.5;
    }
    aScore += res;
    print('game $g: a=${aWhite ? 'W' : 'B'} ${end ?? 'cap'} plies ${s.ply} -> $res');
  }
  print('level $a vs $b: ${aScore}/$games, avg plies ${plies ~/ games}, '
      'hung (a, b) $hung, ${sw.elapsedMilliseconds ~/ 1000}s');
}
