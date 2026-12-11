/// Pieces, squares and castling rights as docs/games/chess.md §3 numbers them. These numbers are
/// part of the move codes, the hash and the position keys, so they are fixed forever.
library;

/// The empty square.
const empty = 0;

/// Piece types, the low three bits of a piece.
const pawn = 1;
const knight = 2;
const bishop = 3;
const rook = 4;
const queen = 5;
const king = 6;

/// The colour bit: a black piece is `black | type` (9–14), a white one just its type (1–6).
const black = 8;

/// Castling rights, bit 0–3 (sheet §3).
const whiteKingSide = 1;
const whiteQueenSide = 2;
const blackKingSide = 4;
const blackQueenSide = 8;
const allCastling = 15;

/// A square's file (0 = a) and rank (0 = the first rank): squares are `rank * 8 + file`.
int fileOf(int square) => square & 7;
int rankOf(int square) => square >> 3;

/// The 32 pieces where a game starts, a1 first.
const startSquares = [
  rook, knight, bishop, queen, king, bishop, knight, rook, //
  pawn, pawn, pawn, pawn, pawn, pawn, pawn, pawn, //
  0, 0, 0, 0, 0, 0, 0, 0, //
  0, 0, 0, 0, 0, 0, 0, 0, //
  0, 0, 0, 0, 0, 0, 0, 0, //
  0, 0, 0, 0, 0, 0, 0, 0, //
  black | pawn, black | pawn, black | pawn, black | pawn, //
  black | pawn, black | pawn, black | pawn, black | pawn, //
  black | rook, black | knight, black | bishop, black | queen, //
  black | king, black | bishop, black | knight, black | rook,
];
