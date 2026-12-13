/// Who the player plays against (docs/games/chess.md §2). The names are the options JSON, so they
/// are stable forever.
enum ChessOpponent { bot, two }

/// A side of the board.
enum ChessSide { white, black }

/// The player's side against the bot: fixed, or drawn by the deal. The names are the options
/// JSON, so they are stable forever.
enum ChessSidePick { white, black, random }

/// The weakest and strongest bot level (sheet §2).
const minLevel = 1;
const maxLevel = 10;

/// The options of a chess game (sheet §2). A 2-player game keeps the last level and side, so
/// switching back to the bot restores them; they mean nothing for it.
///
/// No default here: the defaults (C1–C3) live only in `ChessRules.defaultOptions`.
final class ChessOptions {
  const ChessOptions({
    required this.opponent,
    required this.level,
    required this.side,
  });

  final ChessOpponent opponent;

  /// The bot's level, [minLevel]–[maxLevel].
  final int level;

  final ChessSidePick side;

  /// Whether [level] is within the limits.
  bool get isValid => level >= minLevel && level <= maxLevel;
}
