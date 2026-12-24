// The chess bot as a program, so tool/chess_ladder.dart can play two builds of it against each
// other. Compile one in each checkout to compare (from the repo root):
//
//   dart compile exe tool/chess_player.dart -o /tmp/player-old
//
// One request per line on stdin, `level seed move move …`, the moves from the start position in
// UCI letters (`e2e4`, `e7e8q`); one line on stdout per request, the bot's move.
import 'dart:convert';
import 'dart:io';

import 'package:plainsimplegames_core/games/chess/bot/bot.dart';
import 'package:plainsimplegames_core/games/chess/deal.dart';
import 'package:plainsimplegames_core/games/chess/fen.dart';
import 'package:plainsimplegames_core/games/chess/move.dart';
import 'package:plainsimplegames_core/games/chess/options.dart';
import 'package:plainsimplegames_core/games/chess/rules.dart';
import 'package:plainsimplegames_core/games/chess/state.dart';

const _rules = ChessRules();

/// The start of a game without a bot's side in it, so either side can be asked for a move.
ChessState startState() => _rules.start(
  const ChessOptions(
    opponent: ChessOpponent.two,
    level: minLevel,
    side: ChessSidePick.white,
  ),
  ChessDeal.twoPlayers,
);

/// [move] in UCI letters.
String uciOf(ChessMove move) =>
    '${squareName(move.from)}${squareName(move.to)}'
    '${move.promotion == 0 ? '' : ' nbrq'[move.promotion]}';

/// The legal move of [state] written [uci]. Throws [FormatException] when there is none.
ChessMove moveOf(ChessState state, String uci) => _rules
    .legalMoves(state)
    .firstWhere(
      (m) => uciOf(m) == uci,
      orElse: () => throw FormatException('Not a legal move: $uci'),
    );

/// The answer to one request line.
String answer(String request) {
  final [level, seed, ...moves] = request.trim().split(' ');
  var state = startState();
  for (final uci in moves) {
    state = _rules.apply(state, moveOf(state, uci));
  }
  return uciOf(botMove(state, level: int.parse(level), seed: int.parse(seed)));
}

Future<void> main() async {
  final lines = stdin.transform(utf8.decoder).transform(const LineSplitter());
  await for (final line in lines) {
    stdout.writeln(answer(line));
  }
}
