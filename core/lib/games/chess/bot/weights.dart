/// The weights of the bot's evaluation (docs/games/chess.md §8.5): one number per feature of
/// `eval.dart` and game phase, in centipawns. Material is not here: it is fixed (sheet §8.5).
///
/// The list between the markers is meant to be rewritten whole by a script (the tuner of #155
/// fits it to game results with `trace` in `eval.dart`); the values now are hand-set start
/// values from simple rules (central squares, development, castled king, advanced pawns).
///
/// Layout: the middlegame weight of every feature in feature order, then the endgame weight of
/// every feature in the same order ([evalFeatureCount] each, see `eval.dart` for the order).
/// The piece-square tables are from White's side, square a1 first; Black's use the mirror.
library;

/// How many features the evaluation has: 6 × 64 piece-square entries and 23 others.
const evalFeatureCount = 407;

// BEGIN GENERATED WEIGHTS
const evalWeights = <int>[
  // ---- middlegame ----
  // pawn, middlegame: rank 1 (a1 … h1) first
  0, 0, 0, 0, 0, 0, 0, 0,
  4, 0, 0, -6, -6, 0, 4, 4,
  3, 3, 5, 7, 7, 5, 3, 3,
  8, 8, 16, 26, 26, 16, 8, 8,
  14, 14, 22, 34, 34, 22, 14, 14,
  24, 24, 24, 24, 24, 24, 24, 24,
  40, 40, 40, 40, 40, 40, 40, 40,
  0, 0, 0, 0, 0, 0, 0, 0,
  // knight, middlegame: rank 1 (a1 … h1) first
  -40, -31, -22, -13, -13, -22, -31, -40,
  -31, -22, -13, -4, -4, -13, -22, -31,
  -22, -13, -4, 5, 5, -4, -13, -22,
  -13, -4, 5, 14, 14, 5, -4, -13,
  -13, 2, 11, 20, 20, 11, 2, -13,
  -22, -7, 2, 11, 11, 2, -7, -22,
  -31, -22, -13, -4, -4, -13, -22, -31,
  -50, -41, -32, -23, -23, -32, -41, -50,
  // bishop, middlegame: rank 1 (a1 … h1) first
  -16, -18, -14, -10, -10, -14, -18, -16,
  -8, 2, 0, 4, 4, 0, 2, -8,
  -4, 0, 10, 8, 8, 10, 0, -4,
  0, 4, 8, 18, 18, 8, 4, 0,
  0, 4, 8, 18, 18, 8, 4, 0,
  -4, 0, 10, 8, 8, 10, 0, -4,
  -8, 2, 0, 4, 4, 0, 2, -8,
  -6, -8, -4, 0, 0, -4, -8, -6,
  // rook, middlegame: rank 1 (a1 … h1) first
  -4, 0, 0, 6, 6, 0, 0, -4,
  -4, 0, 0, 0, 0, 0, 0, -4,
  -4, 0, 0, 0, 0, 0, 0, -4,
  -4, 0, 0, 0, 0, 0, 0, -4,
  -4, 0, 0, 0, 0, 0, 0, -4,
  -4, 0, 0, 0, 0, 0, 0, -4,
  18, 18, 18, 18, 18, 18, 18, 18,
  -4, 0, 0, 0, 0, 0, 0, -4,
  // queen, middlegame: rank 1 (a1 … h1) first
  -4, -2, 0, 2, 2, 0, -2, -4,
  -2, 0, 2, 4, 4, 2, 0, -2,
  0, 2, 4, 6, 6, 4, 2, 0,
  -2, 0, 2, 4, 4, 2, 0, -2,
  -2, 0, 2, 4, 4, 2, 0, -2,
  -4, -2, 0, 2, 2, 0, -2, -4,
  -6, -4, -2, 0, 0, -2, -4, -6,
  -8, -6, -4, -2, -2, -4, -6, -8,
  // king, middlegame: rank 1 (a1 … h1) first
  18, 28, 8, -4, -4, 8, 28, 18,
  4, 4, -8, -16, -16, -8, 4, 4,
  -24, -28, -32, -36, -36, -32, -28, -24,
  -34, -38, -42, -46, -46, -42, -38, -34,
  -44, -48, -52, -56, -56, -52, -48, -44,
  -54, -58, -62, -66, -66, -62, -58, -54,
  -64, -68, -72, -76, -76, -72, -68, -64,
  -74, -78, -82, -86, -86, -82, -78, -74,
  4, // mobility: knight, per square
  5, // mobility: bishop
  2, // mobility: rook
  1, // mobility: queen
  -10, // pawn: doubled (each extra pawn on a file)
  -10, // pawn: isolated
  5, // pawn: defended by a pawn
  2, // passed pawn on rank 2
  4, // passed pawn on rank 3
  10, // passed pawn on rank 4
  20, // passed pawn on rank 5
  34, // passed pawn on rank 6
  50, // passed pawn on rank 7
  25, // bishop pair
  20, // rook on an open file
  10, // rook on a half-open file
  10, // king: shield pawn
  -15, // king: open file beside it
  8, // king zone attacked: by a knight, per square
  6, // king zone attacked: by a bishop
  8, // king zone attacked: by a rook
  12, // king zone attacked: by a queen
  10, // side to move
  // ---- endgame ----
  // pawn, endgame: rank 1 (a1 … h1) first
  0, 0, 0, 0, 0, 0, 0, 0,
  0, 0, 0, 0, 0, 0, 0, 0,
  4, 4, 4, 4, 4, 4, 4, 4,
  10, 10, 10, 10, 10, 10, 10, 10,
  20, 20, 20, 20, 20, 20, 20, 20,
  34, 34, 34, 34, 34, 34, 34, 34,
  55, 55, 55, 55, 55, 55, 55, 55,
  0, 0, 0, 0, 0, 0, 0, 0,
  // knight, endgame: rank 1 (a1 … h1) first
  -30, -22, -14, -6, -6, -14, -22, -30,
  -22, -14, -6, 2, 2, -6, -14, -22,
  -14, -6, 2, 10, 10, 2, -6, -14,
  -6, 2, 10, 18, 18, 10, 2, -6,
  -6, 2, 10, 18, 18, 10, 2, -6,
  -14, -6, 2, 10, 10, 2, -6, -14,
  -22, -14, -6, 2, 2, -6, -14, -22,
  -30, -22, -14, -6, -6, -14, -22, -30,
  // bishop, endgame: rank 1 (a1 … h1) first
  -12, -8, -4, 0, 0, -4, -8, -12,
  -8, -4, 0, 4, 4, 0, -4, -8,
  -4, 0, 4, 8, 8, 4, 0, -4,
  0, 4, 8, 12, 12, 8, 4, 0,
  0, 4, 8, 12, 12, 8, 4, 0,
  -4, 0, 4, 8, 8, 4, 0, -4,
  -8, -4, 0, 4, 4, 0, -4, -8,
  -12, -8, -4, 0, 0, -4, -8, -12,
  // rook, endgame: rank 1 (a1 … h1) first
  0, 0, 0, 0, 0, 0, 0, 0,
  0, 0, 0, 0, 0, 0, 0, 0,
  0, 0, 0, 0, 0, 0, 0, 0,
  0, 0, 0, 0, 0, 0, 0, 0,
  0, 0, 0, 0, 0, 0, 0, 0,
  0, 0, 0, 0, 0, 0, 0, 0,
  12, 12, 12, 12, 12, 12, 12, 12,
  0, 0, 0, 0, 0, 0, 0, 0,
  // queen, endgame: rank 1 (a1 … h1) first
  -12, -7, -2, 3, 3, -2, -7, -12,
  -7, -2, 3, 8, 8, 3, -2, -7,
  -2, 3, 8, 13, 13, 8, 3, -2,
  3, 8, 13, 18, 18, 13, 8, 3,
  3, 8, 13, 18, 18, 13, 8, 3,
  -2, 3, 8, 13, 13, 8, 3, -2,
  -7, -2, 3, 8, 8, 3, -2, -7,
  -12, -7, -2, 3, 3, -2, -7, -12,
  // king, endgame: rank 1 (a1 … h1) first
  -36, -27, -18, -9, -9, -18, -27, -36,
  -27, -18, -9, 0, 0, -9, -18, -27,
  -18, -9, 0, 9, 9, 0, -9, -18,
  -9, 0, 9, 18, 18, 9, 0, -9,
  -9, 0, 9, 18, 18, 9, 0, -9,
  -18, -9, 0, 9, 9, 0, -9, -18,
  -27, -18, -9, 0, 0, -9, -18, -27,
  -36, -27, -18, -9, -9, -18, -27, -36,
  4, // mobility: knight, per square
  5, // mobility: bishop
  4, // mobility: rook
  2, // mobility: queen
  -20, // pawn: doubled (each extra pawn on a file)
  -12, // pawn: isolated
  6, // pawn: defended by a pawn
  8, // passed pawn on rank 2
  12, // passed pawn on rank 3
  24, // passed pawn on rank 4
  42, // passed pawn on rank 5
  70, // passed pawn on rank 6
  105, // passed pawn on rank 7
  45, // bishop pair
  10, // rook on an open file
  5, // rook on a half-open file
  0, // king: shield pawn
  0, // king: open file beside it
  0, // king zone attacked: by a knight, per square
  0, // king zone attacked: by a bishop
  0, // king zone attacked: by a rook
  0, // king zone attacked: by a queen
  5, // side to move
];
// END GENERATED WEIGHTS
