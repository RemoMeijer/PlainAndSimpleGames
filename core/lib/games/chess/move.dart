/// The promotion values of a move (docs/games/chess.md §5): the piece a pawn becomes on the last
/// rank. Each is its piece type minus one (`pieces.dart`).
const promoteToKnight = 1;
const promoteToBishop = 2;
const promoteToRook = 3;
const promoteToQueen = 4;

const _codeLimit = 1 << 15;

/// A chess move (sheet §5): an extension type over its code, which saves store.
///
/// The code is `from | to << 6 | promotion << 12`, squares 0–63 numbered `rank * 8 + file`.
/// Castling is the king's move of two files, en passant the pawn's move to the en-passant
/// square. Any int can be cast to a move, so a move value may be invalid: [isValid] says, and
/// `isLegal` checks it first.
extension type const ChessMove._(int code) {
  const ChessMove(int from, int to, {int promotion = 0})
    : assert(from >= 0 && from < 64 && to >= 0 && to < 64 && from != to),
      assert(promotion >= 0 && promotion <= promoteToQueen),
      code = from | to << 6 | promotion << 12;

  /// The move with [code], or null when [code] is not one: below 0, from 2^15, from = to, or a
  /// promotion value 5–7 (sheet §5). Never throws.
  static ChessMove? decode(int code) =>
      _isValidCode(code) ? ChessMove._(code) : null;

  /// Whether this is a move sheet §5 allows on some board. An invalid move is never legal.
  bool get isValid => _isValidCode(code);

  int get from => code & 63;
  int get to => (code >> 6) & 63;

  /// 0 for none, otherwise [promoteToKnight] … [promoteToQueen].
  int get promotion => (code >> 12) & 7;
}

bool _isValidCode(int code) =>
    code >= 0 &&
    code < _codeLimit &&
    code & 63 != (code >> 6) & 63 &&
    (code >> 12) <= promoteToQueen;
