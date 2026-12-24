/// The bot's opening book (docs/games/chess.md §8.6): the named opening lines as one string,
/// and its reader. `tool/chess_book.dart` writes the data between the marker lines.
///
/// The source of the lines is the opening names list of lichess-org/chess-openings
/// (github.com/lichess-org/chess-openings, public domain, CC0): credit to lichess. Until the
/// script has run on it (#154), the data comes from a few main lines typed by hand.
///
/// The string is the tree of moves from the start position, depth first. For each position
/// with book moves, each of its moves is, in characters of [bookAlphabet]:
///
/// * the move's index among the position's legal moves sorted by move code (one character:
///   no opening position has as many moves as the alphabet has characters);
/// * `weight * 4 + more * 2 + children`, where the weight is an index into [bookWeights],
///   `more` says another move of this position follows the move's subtree, and `children`
///   says the position after the move has book moves.
///
/// Those moves follow at once, unless that position came up before (another move order): it
/// is written only once, and the reader, which walks the same way, knows that it was.
library;

import 'dart:typed_data';

import 'board.dart';
import 'bot/opening.dart';
import 'fen.dart';
import 'move.dart';

/// The 91 characters of the book string: printable ASCII without `'`, `\` and `$`.
const bookAlphabet =
    '!"#%&()*+,-./0123456789:;<=>?@ABCDEFGHIJKLMNOPQRSTUVWXYZ[]^_`'
    'abcdefghijklmnopqrstuvwxyz{|}~';

/// The weights a book move can have. Exact where counts are small, coarser above, so that a
/// move of 1 line beside one of 1,000 is still rare.
const bookWeights = [
  1, 2, 3, 4, 5, 6, 8, 10, 13, 16, //
  20, 25, 32, 40, 50, 64, 80, 100, 128, 160, 200, 256,
];

/// A book read from its string form. The table by position key is built the first time it is
/// used.
final class EncodedBook implements OpeningBook {
  EncodedBook(this.data);

  /// The encoded tree; empty for an empty book.
  final String data;

  late final Map<int, List<BookMove>> _table = _decode();

  /// Throws [FormatException] for a damaged string.
  @override
  List<BookMove> movesAt(int key) => _table[key] ?? const [];

  Map<int, List<BookMove>> _decode() {
    final table = <int, List<BookMove>>{};
    if (data.isEmpty) return table;
    final board = boardFromFen(startFen);
    final seen = {board.key};
    final legal = Int32List(maxMoves);
    var at = 0;

    Never damaged(String what) =>
        throw FormatException('Damaged opening book at $at: $what');

    int next() {
      if (at >= data.length) damaged('it ends too soon');
      final value = bookAlphabet.indexOf(data[at]);
      if (value < 0) damaged('not a book character');
      at++;
      return value;
    }

    void read() {
      final n = board.generate(legal, 0);
      final sorted = legal.sublist(0, n)
        ..sort((a, b) => (a & moveCodeMask) - (b & moveCodeMask));
      final moves = table[board.key] = <BookMove>[];
      var more = true;
      while (more) {
        final index = next();
        if (index >= sorted.length) damaged('no such move');
        final move = ChessMove.decode(sorted[index] & moveCodeMask)!;
        if (moves.any((m) => m.move == move)) damaged('a move twice');
        final info = next();
        if (info >> 2 >= bookWeights.length) damaged('no such weight');
        more = info & 2 != 0;
        moves.add((move: move, weight: bookWeights[info >> 2]));
        board.make(sorted[index]);
        if (seen.add(board.key) && info & 1 != 0) read();
        board.unmake();
      }
    }

    read();
    if (at != data.length) damaged('something is left over');
    return table;
  }
}

/// The bot's book.
final OpeningBook chessBook = EncodedBook(_book);

// The book starts here: tool/chess_book.dart writes it.
// 16 named lines: 96 positions, 111 moves.
const _book =
    '3B&6/4343*+%1":"2!7"2";!:*0%6"6"#"<"""+"+"2!6"%"&"7!5"%"<"8!#./*0%5"#"<"'
    '5"0".!1"5"#"<"6"0"1!*"0"1"7"*";!.%8"&"."""<"-"7":!1"8"*"."9"F"?!22%*6(1%'
    '0"7"/""!4","9"B"?"1"A!3(6(4%,"""-"B!5","7"8"3"5"C!*%%","7"#"6"%"@!1"&"("'
    '9"+"5!';
// The book ends here.
