import 'package:plainsimplegames_core/engine/rng.dart';
import 'package:plainsimplegames_core/games/chess/book.dart';
import 'package:plainsimplegames_core/games/chess/bot/bot.dart';
import 'package:plainsimplegames_core/games/chess/deal.dart';
import 'package:plainsimplegames_core/games/chess/move.dart';
import 'package:plainsimplegames_core/games/chess/options.dart';
import 'package:plainsimplegames_core/games/chess/pieces.dart';
import 'package:plainsimplegames_core/games/chess/rules.dart';
import 'package:plainsimplegames_core/games/chess/state.dart';

import '../../session/opponent.dart';

const _rules = ChessRules();

/// The bot as the controller plays it (docs/games/chess.md §8, §9): it moves whenever the side
/// to move is not the player's, which never happens between two players.
const chessOpponent = Opponent<ChessOptions, ChessDeal, ChessState, ChessMove>(
  toMove: chessBotToMove,
  move: chessComputerMove,
  pace: chessPace,
);

/// Whether the bot is to move in [state]: a game against it, and not the player's turn.
bool chessBotToMove(ChessState state) => switch (state.human) {
  null => false,
  final human => (human == ChessSide.white) != state.whiteToMove,
};

/// The bot's move in [state], in a game dealt [deal] with [options]. Runs in an isolate of its
/// own, so it must stay top-level (see [Opponent.move]).
ChessMove chessComputerMove(
  ChessOptions options,
  ChessDeal deal,
  ChessState state,
) => botMove(state, level: options.level, seed: deal.bot);

/// How long the bot takes at least for [move] in [state] (sheet §8.7): about 0.5–0.8 s for a
/// forcing move (a capture, a check, a way out of check) and a known opening move, which a
/// person also plays quickly, and 0.9–1.5 s otherwise. Varied by the position and the move rather than by chance, so a
/// replayed game waits the same; `Opponent.pace` is not given the deal, so its seed can't mix
/// in, and the position alone already varies from move to move.
Duration chessPace(ChessState state, ChessMove move) {
  final rng = Rng((state.key ^ move.code) & 0xFFFFFFFF);
  final ms = _forcing(state, move) || _known(state, move)
      ? 500 + rng.nextInt(301)
      : 900 + rng.nextInt(601);
  return Duration(milliseconds: ms);
}

bool _known(ChessState state, ChessMove move) =>
    chessBook.movesAt(state.key).any((known) => known.move == move);

bool _forcing(ChessState state, ChessMove move) {
  final piece = state.board[move.from];
  final takes =
      state.board[move.to] != empty ||
      (piece & 7 == pawn && move.to == state.enPassant);
  return takes ||
      _rules.inCheck(state) ||
      _rules.inCheck(_rules.apply(state, move));
}
