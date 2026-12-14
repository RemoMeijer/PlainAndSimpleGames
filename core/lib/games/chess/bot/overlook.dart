import 'dart:math' as math;
import 'dart:typed_data';

import '../board.dart';
import '../pieces.dart';
import 'eval.dart';
import 'seed.dart';

/// How much each feature of a move makes it harder (above 0) or easier (below 0) to see,
/// in sixteenths of a logit (docs/games/chess.md §8.2's table). Tunable guesses, judged by the
/// ladder and by play; #156 may fit them from human games.
abstract final class OverlookWeights {
  /// Any capture.
  static const capture = -24;

  /// Per pawn's worth (100 centipawns) of the piece taken: the bigger the prize, the easier.
  static const prize = -4;

  /// Per square a capture reaches beyond the next one.
  static const captureReach = 3;

  /// A move that gives check.
  static const check = -16;

  /// Moving a piece the opponent attacks.
  static const attackedPiece = -12;

  /// A pawn promoting to a queen.
  static const queening = -16;

  /// Promoting to anything but a queen.
  static const underpromotion = 32;

  /// Per square a bishop, rook or queen travels beyond two.
  static const longMove = 4;

  /// Any knight move, and a knight move back towards its own side on top.
  static const knightMove = 5;
  static const knightRetreat = 8;

  /// Any other piece moving back towards its own side.
  static const backward = 10;

  /// A quiet move, per square beyond two between it and the last move's square.
  static const farFromLast = 2;
}

/// The chance, in 1/65536, that a move with log-odds `z` sixteenths is overlooked: index
/// `z + _logitRange`, clamped to the table.
const _logitRange = 160;
final Int32List _chance = Int32List.fromList([
  for (var z = -_logitRange; z <= _logitRange; z++)
    (65536 / (1 + math.exp(-z / 16))).round().clamp(0, 65535),
]);

/// Which moves one level of the bot sees in a position (sheet §8.2), on its own moves and on
/// its opponent's inside the search alike.
///
/// Each move gets a chance of being overlooked from the level's base and the move's features,
/// and a roll of the game's seed, the position key and the move decides. The same position and
/// move always give the same answer, so the bot overlooks the same moves on every line.
final class Overlook {
  Overlook(this._base, this._salt);

  /// The level's log-odds for a plain quiet move (`BotLevel.overlook`).
  final int _base;
  final int _salt;

  /// Whether the side to move, not in check, always sees [move] on [board]: taking the piece
  /// that just moved (it stands on [lastTo]), or taking a piece that is undefended or worth
  /// more than the taker from at most two squares away. In check every move is seen; the
  /// caller doesn't ask then. Leaves [board] as it was.
  static bool alwaysSeen(Board board, int move, int lastTo) {
    final sq = board.squares;
    final from = move & 63;
    final to = (move >> 6) & 63;
    final victim = sq[to];
    // En passant always takes the pawn that just moved: the rules allow it only then.
    if (move & enPassantFlag != 0) return true;
    if (victim == empty) return false;
    if (to == lastTo) return true;
    if (_distance(from, to) > 2) return false;
    final taker = sq[from] & 7;
    if (pieceValues[victim & 7] > pieceValues[taker] || taker == king) {
      return true;
    }
    // Asked with the capture made: a defender behind the taker, on the line it leaves, counts.
    board.make(move);
    final defended = board.isAttacked(to, byWhite: victim < black);
    board.unmake();
    return !defended;
  }

  /// The log-odds, in sixteenths, that [move] on [board] is overlooked, before knowing whether
  /// it gives check (the caller adds [OverlookWeights.check] after making it). [lastTo] is the
  /// square of the last move, or -1.
  int hardness(Board board, int move, int lastTo) {
    final sq = board.squares;
    final from = move & 63;
    final to = (move >> 6) & 63;
    final piece = sq[from];
    final type = piece & 7;
    final victim = move & enPassantFlag != 0 ? pawn : sq[to] & 7;
    final reach = _distance(from, to);
    final white = piece < black;
    // Ranks gained towards the opponent: below 0 is a move back.
    final forward = white ? (to >> 3) - (from >> 3) : (from >> 3) - (to >> 3);
    var z = _base;

    if (victim != empty) {
      z += OverlookWeights.capture;
      z += OverlookWeights.prize * pieceValues[victim] ~/ 100;
      z += OverlookWeights.captureReach * (reach - 1);
    } else if (lastTo >= 0) {
      final near = math.min(_distance(from, lastTo), _distance(to, lastTo));
      if (near > 2) z += OverlookWeights.farFromLast * (near - 2);
    }
    final promotion = (move >> 12) & 7;
    if (promotion != 0) {
      z += promotion == 4
          ? OverlookWeights.queening
          : OverlookWeights.underpromotion;
    }
    if (type == knight) {
      z += OverlookWeights.knightMove;
      if (forward < 0) z += OverlookWeights.knightRetreat;
    } else if (type != pawn && forward < 0) {
      z += OverlookWeights.backward;
    }
    if (type == bishop || type == rook || type == queen) {
      if (reach > 2) z += OverlookWeights.longMove * (reach - 2);
    }
    if (type != king && board.isAttacked(from, byWhite: !white)) {
      z += OverlookWeights.attackedPiece;
    }
    return z;
  }

  /// Whether [move] in the position with [key] is overlooked, at log-odds [z] sixteenths.
  bool overlooked(int key, int move, int z) {
    final index = (z + _logitRange).clamp(0, 2 * _logitRange);
    return roll(_salt, key, move & moveCodeMask) & 0xFFFF < _chance[index];
  }
}

/// The king's distance between two squares: the larger of the file and rank steps.
int _distance(int a, int b) =>
    math.max(((a & 7) - (b & 7)).abs(), ((a >> 3) - (b >> 3)).abs());
