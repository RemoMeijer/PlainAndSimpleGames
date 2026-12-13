import 'dart:typed_data';

import '../../engine/rng.dart';
import 'pieces.dart';

/// The position keys of docs/games/chess.md §3: 64-bit Zobrist keys over the board, the side to
/// move, the castling rights and the en-passant square. Repetition (§6) compares them, so the
/// table is frozen forever by the test vector in `zobrist_test.dart`.
///
/// Drawn once from `Rng` with this fixed seed (the sheet's approval date), each key as two
/// draws, high half first, in this order: the twelve pieces (white pawn … king, then black)
/// on squares 0–63, black to move, the four castling rights (bit 0–3), and the en-passant
/// file a–h. The en-passant square's file is enough: its rank follows from the side to move.
/// Native 64-bit ints: correct on the Dart VM (Android, iOS, tests), not when compiled to
/// JavaScript, as `Rng`.
const zobristSeed = 20261211;

final _keys = () {
  final rng = Rng(zobristSeed);
  int next() => rng.nextUint32() << 32 | rng.nextUint32();
  final pieces = Int64List(16 * 64);
  for (final colour in const [0, black]) {
    for (var type = pawn; type <= king; type++) {
      for (var square = 0; square < 64; square++) {
        pieces[(colour | type) << 6 | square] = next();
      }
    }
  }
  final blackToMove = next();
  final rights = [for (var bit = 0; bit < 4; bit++) next()];
  final castling = Int64List(16);
  for (var set = 1; set < 16; set++) {
    for (var bit = 0; bit < 4; bit++) {
      if (set & 1 << bit != 0) castling[set] ^= rights[bit];
    }
  }
  final enPassant = Int64List.fromList([for (var f = 0; f < 8; f++) next()]);
  return (pieces, blackToMove, castling, enPassant);
}();

/// The key of a piece on a square: `zobristPieces[piece << 6 | square]` (0 for no piece).
final Int64List zobristPieces = _keys.$1;

/// Mixed in when black is to move.
final int zobristBlackToMove = _keys.$2;

/// The key of each of the 16 sets of castling rights: the rights' own keys mixed together.
final Int64List zobristCastling = _keys.$3;

/// The key of an en-passant square, by its file.
final Int64List zobristEnPassant = _keys.$4;

/// The key of a position, computed from scratch; `Board` keeps it up to date move by move.
int positionKey(
  List<int> squares, {
  required bool whiteToMove,
  required int castling,
  required int enPassant,
}) {
  var key = 0;
  for (var square = 0; square < 64; square++) {
    key ^= zobristPieces[squares[square] << 6 | square];
  }
  if (!whiteToMove) key ^= zobristBlackToMove;
  key ^= zobristCastling[castling];
  if (enPassant >= 0) key ^= zobristEnPassant[enPassant & 7];
  return key;
}
