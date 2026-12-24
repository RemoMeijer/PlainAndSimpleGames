/// The weights of the bot's evaluation (docs/games/chess.md §8.5): one number per feature of
/// `eval.dart` and game phase, in centipawns. Material is not here: it is fixed (sheet §8.5).
///
/// The list between the markers is written whole by `tool/chess_train/tune.py`, never by hand:
/// it fits the weights to positions of the lichess evaluation database (CC0) and Stockfish's
/// scores of them, starting from hand-set values (`tool/chess_train/start_weights.json`).
/// `tool/chess_train/weights.manifest.json` names the data and the arguments.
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
  -9, -9, -14, -25, -8, 15, 37, -3,
  -10, -8, -7, -12, 5, 3, 29, 0,
  3, -4, 8, 15, 21, 27, 29, 13,
  21, 16, 20, 30, 50, 61, 53, 47,
  51, 54, 54, 80, 94, 128, 106, 82,
  73, 54, 68, 80, 70, 38, 1, 2,
  0, 0, 0, 0, 0, 0, 0, 0,
  // knight, middlegame: rank 1 (a1 … h1) first
  -58, -47, -37, -25, -19, -16, -43, -42,
  -56, -40, -15, 1, 2, -4, -23, -19,
  -46, -17, -11, 3, 21, -3, 7, -27,
  -11, -5, 16, 14, 25, 31, 32, 7,
  8, 6, 10, 54, -10, 40, -6, 39,
  -18, 36, 25, 50, 65, 74, 29, 11,
  -24, -21, 20, 33, 27, 42, -8, 6,
  -146, -43, -30, -26, -10, -48, -39, -114,
  // bishop, middlegame: rank 1 (a1 … h1) first
  -3, 24, -15, -17, -14, -22, 0, -12,
  3, 13, 22, -6, 4, 11, 28, 8,
  -4, 6, 6, 3, 1, 2, 4, 12,
  -8, -12, -14, 21, 14, -12, -8, 16,
  -2, 0, 3, 20, 10, 20, 1, -19,
  3, 19, 10, 25, 28, 67, 36, 20,
  -27, -8, -3, 2, 4, -10, -18, -12,
  -40, -18, -12, -30, -17, -31, -8, -27,
  // rook, middlegame: rank 1 (a1 … h1) first
  -19, -3, -5, 4, 14, 11, 30, -9,
  -28, -27, -18, -15, -11, 1, 12, -16,
  -19, -8, -22, -21, -6, -1, 40, 26,
  -20, -22, -19, -14, -11, -16, 17, 5,
  -11, -2, -3, 6, 9, 22, 40, 23,
  -1, 16, 13, 29, 49, 59, 51, 36,
  6, -10, 29, 45, 44, 58, 29, 55,
  26, 29, 31, 37, 32, 26, 23, 29,
  // queen, middlegame: rank 1 (a1 … h1) first
  -1, -4, 0, 6, 14, -13, -12, -6,
  -10, -3, 4, 14, 14, 16, 11, 22,
  -10, -2, -5, -17, -5, -4, 15, 22,
  -6, -27, -21, -13, -14, -8, 9, 24,
  -15, -26, -23, -27, -14, -3, 5, 23,
  -22, -8, -18, -9, 23, 52, 58, 45,
  -35, -60, -27, -5, -6, 30, 9, 71,
  -71, -5, 3, 2, 8, 13, 8, -1,
  // king, middlegame: rank 1 (a1 … h1) first
  -2, 60, 47, -57, 11, -38, 38, 32,
  25, 14, 10, -26, -26, -15, 38, 30,
  -34, -20, -34, -49, -56, -58, -48, -63,
  -41, -36, -47, -55, -64, -60, -54, -69,
  -46, -39, -49, -58, -62, -52, -45, -56,
  -51, -45, -49, -60, -61, -52, -44, -53,
  -60, -54, -62, -69, -69, -62, -54, -62,
  -74, -70, -77, -83, -82, -77, -72, -75,
  9, // mobility: knight, per square
  9, // mobility: bishop
  3, // mobility: rook
  3, // mobility: queen
  -35, // pawn: doubled (each extra pawn on a file)
  -6, // pawn: isolated
  3, // pawn: defended by a pawn
  -37, // passed pawn on rank 2
  -46, // passed pawn on rank 3
  -28, // passed pawn on rank 4
  7, // passed pawn on rank 5
  38, // passed pawn on rank 6
  97, // passed pawn on rank 7
  34, // bishop pair
  56, // rook on an open file
  32, // rook on a half-open file
  17, // king: shield pawn
  -24, // king: open file beside it
  26, // king zone attacked: by a knight, per square
  21, // king zone attacked: by a bishop
  24, // king zone attacked: by a rook
  18, // king zone attacked: by a queen
  20, // side to move
  // ---- endgame ----
  // pawn, endgame: rank 1 (a1 … h1) first
  0, 0, 0, 0, 0, 0, 0, 0,
  25, 22, 19, -5, 26, 24, 8, 5,
  4, 1, -4, 3, 4, 4, -9, -9,
  13, 14, -8, -10, -7, -1, 2, -3,
  42, 26, 14, -12, -5, 6, 17, 14,
  71, 60, 43, 6, 2, 18, 30, 35,
  80, 73, 72, 49, 30, 40, 48, 46,
  0, 0, 0, 0, 0, 0, 0, 0,
  // knight, endgame: rank 1 (a1 … h1) first
  -59, -55, -29, -22, -20, -35, -51, -48,
  -34, -22, -23, -20, -18, -18, -22, -29,
  -28, -12, -1, 17, 12, -9, -15, -22,
  -11, 7, 22, 34, 34, 22, 9, -13,
  5, 12, 39, 46, 61, 44, 39, 5,
  -8, 7, 26, 25, 17, 25, 8, -6,
  -21, -2, 11, 26, 14, -5, -10, -24,
  -57, -18, 5, 2, 7, -14, -19, -59,
  // bishop, endgame: rank 1 (a1 … h1) first
  -28, -18, -19, -13, -23, -7, -24, -28,
  -7, -19, -11, -7, -8, -17, -10, -28,
  -3, 8, 10, 20, 23, 5, -11, -6,
  -2, 8, 30, 14, 9, 14, 5, -25,
  3, 21, 12, 22, 16, 11, 18, 12,
  6, 7, 11, 4, 7, 13, 11, 20,
  -6, 8, 5, 14, 15, 10, 1, -13,
  10, 4, 11, 9, 13, 1, 0, -8,
  // rook, endgame: rank 1 (a1 … h1) first
  2, -14, -2, -16, -22, -12, -31, -22,
  -8, -10, -3, -7, -12, -22, -28, -20,
  -1, -1, 6, 0, -6, -4, -22, -19,
  25, 23, 23, 16, 13, 22, 7, 0,
  37, 37, 39, 27, 23, 32, 27, 20,
  39, 35, 37, 25, 18, 26, 23, 20,
  31, 40, 36, 31, 24, 25, 22, 13,
  11, 22, 23, 27, 23, 26, 21, 15,
  // queen, endgame: rank 1 (a1 … h1) first
  -24, -22, -22, -14, -36, -30, -24, -19,
  -11, -16, -15, -20, -16, -30, -39, -17,
  -3, 4, 10, 12, 16, 27, 4, -3,
  14, 16, 22, 30, 27, 32, 22, 24,
  21, 35, 33, 44, 49, 41, 47, 40,
  18, 23, 39, 37, 36, 43, 25, 26,
  18, 33, 30, 30, 34, 25, 23, 18,
  2, -3, 2, 4, 7, 7, 0, 0,
  // king, endgame: rank 1 (a1 … h1) first
  -48, -54, -39, -33, -55, -32, -53, -101,
  -36, -23, -26, -18, -16, -17, -34, -58,
  -42, -21, -10, 1, 3, -7, -18, -39,
  -29, 1, 13, 27, 21, 8, -8, -30,
  -14, 18, 32, 31, 26, 21, 20, -15,
  -8, 22, 27, 22, 15, 27, 35, -3,
  -29, 19, 16, 12, 9, 21, 32, -19,
  -52, -3, -1, -4, -3, -7, -3, -49,
  6, // mobility: knight, per square
  4, // mobility: bishop
  9, // mobility: rook
  13, // mobility: queen
  -20, // pawn: doubled (each extra pawn on a file)
  -15, // pawn: isolated
  13, // pawn: defended by a pawn
  21, // passed pawn on rank 2
  33, // passed pawn on rank 3
  52, // passed pawn on rank 4
  60, // passed pawn on rank 5
  75, // passed pawn on rank 6
  103, // passed pawn on rank 7
  88, // bishop pair
  -4, // rook on an open file
  7, // rook on a half-open file
  -10, // king: shield pawn
  -3, // king: open file beside it
  -16, // king zone attacked: by a knight, per square
  -8, // king zone attacked: by a bishop
  -5, // king zone attacked: by a rook
  15, // king zone attacked: by a queen
  6, // side to move
];
// END GENERATED WEIGHTS
