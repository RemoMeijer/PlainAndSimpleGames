import 'dart:typed_data';

import '../board.dart';
import '../fen.dart';
import '../move.dart';
import '../state.dart';
import 'levels.dart';
import 'seed.dart';

/// A move of an opening book and its weight: how often the bot picks it among the book moves
/// of its position.
typedef BookMove = ({ChessMove move, int weight});

/// An opening book (docs/games/chess.md §8.6): the book moves of a position, looked up by its
/// key, so a book position reached in another move order is still found.
abstract interface class OpeningBook {
  /// The book moves of the position with [key], in a fixed order; empty when the book doesn't
  /// know it.
  List<BookMove> movesAt(int key);
}

/// A book made of lines of moves from the start position, each move written as in UCI
/// (`e2e4`, `e7e8q`): a move's weight is the number of lines through it, as sheet §8.6 counts
/// named lines. The table by position key is built the first time it is used.
final class LineBook implements OpeningBook {
  LineBook(this.lines);

  /// The lines, space-separated moves each.
  final List<String> lines;

  late final Map<int, List<BookMove>> _table = _build();

  @override
  List<BookMove> movesAt(int key) => _table[key] ?? const [];

  /// Throws [FormatException] for a move that is not legal where its line reaches.
  Map<int, List<BookMove>> _build() {
    final table = <int, List<BookMove>>{};
    final legal = Int32List(maxMoves);
    for (final line in lines) {
      final board = boardFromFen(startFen);
      for (final text in line.split(' ')) {
        final code = _uci(text);
        final n = board.generate(legal, 0);
        final move = [
          for (var i = 0; i < n; i++)
            if (legal[i] & moveCodeMask == code) legal[i],
        ];
        if (move.isEmpty) {
          throw FormatException('Not a legal book move: $text in "$line"');
        }
        final moves = table.putIfAbsent(board.key, () => []);
        final at = moves.indexWhere((m) => m.move.code == code);
        if (at < 0) {
          moves.add((move: ChessMove.decode(code)!, weight: 1));
        } else {
          moves[at] = (move: moves[at].move, weight: moves[at].weight + 1);
        }
        board.make(move.single);
      }
    }
    return table;
  }

  static int _uci(String text) {
    final from = text.length >= 4 ? squareNamed(text.substring(0, 2)) : -1;
    final to = text.length >= 4 ? squareNamed(text.substring(2, 4)) : -1;
    final promotion = text.length == 5 ? ' nbrq'.indexOf(text[4]) : 0;
    if (from < 0 || to < 0 || promotion < 0 || text.length > 5) {
      throw FormatException('Not a UCI move: $text');
    }
    return from | to << 6 | promotion << 12;
  }
}

/// A few main lines, until the real book (#154, `core/lib/games/chess/book.dart`) replaces
/// them: enough for the bot's book rules to work and be tested.
final OpeningBook standInBook = LineBook(const [
  // Ruy Lopez, Italian, Scotch
  'e2e4 e7e5 g1f3 b8c6 f1b5 a7a6 b5a4 g8f6 e1g1 f8e7 f1e1 b7b5 a4b3 d7d6',
  'e2e4 e7e5 g1f3 b8c6 f1b5 g8f6 e1g1 f6e4 d2d4',
  'e2e4 e7e5 g1f3 b8c6 f1c4 f8c5 c2c3 g8f6 d2d3',
  'e2e4 e7e5 g1f3 b8c6 f1c4 g8f6 d2d3 f8e7',
  'e2e4 e7e5 g1f3 b8c6 d2d4 e5d4 f3d4 g8f6',
  // Sicilian
  'e2e4 c7c5 g1f3 d7d6 d2d4 c5d4 f3d4 g8f6 b1c3 a7a6',
  'e2e4 c7c5 g1f3 b8c6 d2d4 c5d4 f3d4 g8f6 b1c3 e7e5',
  'e2e4 c7c5 b1c3 b8c6 g2g3 g7g6 f1g2 f8g7',
  // French, Caro-Kann
  'e2e4 e7e6 d2d4 d7d5 b1c3 g8f6 c1g5 f8e7',
  'e2e4 c7c6 d2d4 d7d5 b1c3 d5e4 c3e4 c8f5 e4g3 f5g6',
  // Queen's Gambit, King's Indian, Nimzo-Indian
  'd2d4 d7d5 c2c4 e7e6 b1c3 g8f6 c1g5 f8e7 e2e3 e8g8',
  'd2d4 d7d5 c2c4 c7c6 g1f3 g8f6 b1c3 d5c4',
  'd2d4 g8f6 c2c4 g7g6 b1c3 f8g7 e2e4 d7d6 g1f3 e8g8',
  'd2d4 g8f6 c2c4 e7e6 b1c3 f8b4 e2e3 e8g8',
  // English, Réti
  'c2c4 e7e5 b1c3 g8f6 g1f3 b8c6',
  'g1f3 d7d5 g2g3 g8f6 f1g2 e7e6 e1g1 f8e7',
]);

/// The book move the bot plays in [state] at [level], or null when it thinks for itself
/// (sheet §8.6).
///
/// The bot may play from the book only up to the level's depth (in plies of the game) and
/// only in a position the book knows. Whether it wants to is the level's chance, but with
/// "once out, out": instead of a roll per move it keeps one roll per game
/// ([BotSeed.bookThreshold]) and plays its k-th move of the game from the book while that roll
/// stays below chance^k. That is the same as a fresh roll each move that, once it says no,
/// says no for good, and needs no memory between moves. One deviation: a game that leaves the
/// book and comes back into a book position by transposition may use the book again; the
/// state keeps no record of having left.
///
/// The move among the book moves is picked by weight, rolled from the seed and the position.
ChessMove? bookMove(
  ChessState state,
  BotLevel level,
  BotSeed seed,
  OpeningBook book,
) {
  if (state.ply >= level.bookDepth) return null;
  // The bot's k-th move: White's moves are plies 0, 2, 4…, Black's 1, 3, 5….
  final k = state.ply ~/ 2 + 1;
  var limit = 1 << 32;
  for (var i = 0; i < k && limit > 0; i++) {
    limit = limit * level.bookChance ~/ 100;
  }
  if (seed.bookThreshold >= limit) return null;

  final legal = Int32List(maxMoves);
  final board = state.toBoard();
  final n = board.generate(legal, 0);
  final moves = [
    for (final entry in book.movesAt(state.key))
      for (var i = 0; i < n; i++)
        if (legal[i] & moveCodeMask == entry.move.code) entry,
  ];
  if (moves.isEmpty) return null;
  final total = moves.fold(0, (sum, m) => sum + m.weight);
  var pick = (roll(seed.bookSalt, state.key, 0) >>> 1) % total;
  for (final m in moves) {
    pick -= m.weight;
    if (pick < 0) return m.move;
  }
  return moves.last.move;
}
