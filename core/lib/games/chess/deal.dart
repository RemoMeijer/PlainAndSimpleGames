import '../../engine/rng.dart';
import 'move.dart';
import 'options.dart';

/// A chess deal (docs/games/chess.md §4): the game's random choices, made once. Chess has no
/// random position, so this is only who plays which side, the bot's own seed and, when the bot
/// has White, its first move.
///
/// A class instead of a map, so every deal is checked: two players have nothing; against the
/// bot, `first` is there exactly when the player has Black. Whether it fits the options and
/// whether `first` is legal is `start`'s check.
final class ChessDeal {
  const ChessDeal._({this.side, this.bot = 0, this.first});

  /// The 2-player deal: nothing. JSON `{}`.
  static const twoPlayers = ChessDeal._();

  /// A deal against the bot. [first] is the bot's first move, given exactly when the player
  /// has Black.
  factory ChessDeal.bot({
    required ChessSide side,
    required int bot,
    ChessMove? first,
  }) {
    assert(bot >= 0 && bot < seedCount, 'a uint32 seed');
    assert((side == ChessSide.black) == (first != null));
    return ChessDeal._(side: side, bot: bot, first: first);
  }

  /// The deal for [o] from [seed] (sheet §4): against the bot, drawn from `Rng(seed)` in this
  /// order, frozen forever: the side (only for Random), the bot's seed, its first move.
  factory ChessDeal.dealt(ChessOptions o, int seed) {
    if (o.opponent == ChessOpponent.two) return twoPlayers;
    final rng = Rng(seed);
    final side = switch (o.side) {
      ChessSidePick.white => ChessSide.white,
      ChessSidePick.black => ChessSide.black,
      ChessSidePick.random => ChessSide.values[rng.nextInt(2)],
    };
    final bot = rng.nextUint32();
    return ChessDeal._(
      side: side,
      bot: bot,
      first: side == ChessSide.black ? openingMove(rng) : null,
    );
  }

  /// Reads a deal from a save: `{}`, `{"side": "white", "bot": …}` or
  /// `{"side": "black", "bot": …, "first": …}` with a uint32 seed and a valid move code.
  ///
  /// Throws [FormatException] for anything else, and only that, because saves can be damaged
  /// or edited.
  factory ChessDeal.decode(Object? json) {
    switch (json) {
      case Map<Object?, Object?>(isEmpty: true):
        return twoPlayers;
      case {'side': 'white', 'bot': final int bot} when json.length == 2:
        if (bot >= 0 && bot < seedCount) {
          return ChessDeal._(side: ChessSide.white, bot: bot);
        }
      case {'side': 'black', 'bot': final int bot, 'first': final int first}
          when json.length == 3:
        final move = ChessMove.decode(first);
        if (bot >= 0 && bot < seedCount && move != null) {
          return ChessDeal._(side: ChessSide.black, bot: bot, first: move);
        }
    }
    throw const FormatException(
      'A chess deal is {}, or the side, the bot seed and, for Black, the first move',
    );
  }

  /// The player's side against the bot, or null in a 2-player game.
  final ChessSide? side;

  /// The bot's own seed for this game (sheet §8): its blind spots and its taste. 0 in a
  /// 2-player game.
  final int bot;

  /// The bot's first move as White, or null.
  final ChessMove? first;

  /// The saved form (sheet §4).
  Object? encode() => switch (side) {
    null => const <String, Object?>{},
    final side => {
      'side': side.name,
      'bot': bot,
      if (first case final first?) 'first': first.code,
    },
  };
}

/// The bot's first move as White. Sheet §8.6 makes it a book move by weight when the level's
/// book chance says so, and one of these eight evenly otherwise; until the book exists (#154)
/// it is always one of the eight. When the book lands, the frozen deals of games where the bot
/// has White change, so their vectors get frozen again; saved games keep their own deal.
ChessMove openingMove(Rng rng) =>
    _openingMoves[rng.nextInt(_openingMoves.length)];

/// e4, d4, c4, Nf3, e3, d3, Nc3, g3 (sheet §8.6), in that order.
const _openingMoves = [
  ChessMove(12, 28),
  ChessMove(11, 27),
  ChessMove(10, 26),
  ChessMove(6, 21),
  ChessMove(12, 20),
  ChessMove(11, 19),
  ChessMove(1, 18),
  ChessMove(14, 22),
];
