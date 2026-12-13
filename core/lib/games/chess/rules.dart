import 'dart:math';
import 'dart:typed_data';

import '../../engine/fnv32.dart';
import '../../engine/rules.dart';
import 'board.dart';
import 'deal.dart';
import 'move.dart';
import 'options.dart';
import 'pieces.dart';
import 'state.dart';

/// How a game of chess ended (docs/games/chess.md §6), for the result card.
enum ChessEnd { checkmate, stalemate, notEnoughPieces, repetition, fiftyMoves }

/// The move buffer of every call below: they never nest, and each isolate has its own.
final _moves = Int32List(maxMoves);

/// Chess's rules (docs/games/chess.md): the engine's `Rules` contract on top of the fast
/// [Board]. Each call copies the state into a board, works there, and copies the result back.
final class ChessRules
    implements Rules<ChessOptions, ChessDeal, ChessState, ChessMove> {
  const ChessRules();

  /// Stable forever: names the save file and the stats (sheet §1).
  @override
  String get id => 'chess';

  @override
  int get rulesVersion => 1;

  /// Against the bot, level 3, as White (C1–C3).
  @override
  ChessOptions get defaultOptions => const ChessOptions(
    opponent: ChessOpponent.bot,
    level: 3,
    side: ChessSidePick.white,
  );

  /// Exactly `{"opponent": "bot", "level": 3, "side": "white"}` (sheet §2).
  @override
  Object? encodeOptions(ChessOptions o) => {
    'opponent': o.opponent.name,
    'level': o.level,
    'side': o.side.name,
  };

  /// Accepts exactly the three keys of [encodeOptions] with values sheet §2 allows, and
  /// throws [FormatException] for anything else.
  @override
  ChessOptions decodeOptions(Object? json) {
    if (json
        case {
          'opponent': final String opponent,
          'level': final int level,
          'side': final String side,
        }
        when json.length == 3) {
      final options = ChessOptions(
        opponent: ChessOpponent.values.firstWhere(
          (o) => o.name == opponent,
          orElse: () => _badOptions(),
        ),
        level: level,
        side: ChessSidePick.values.firstWhere(
          (s) => s.name == side,
          orElse: () => _badOptions(),
        ),
      );
      if (options.isValid) return options;
    }
    _badOptions();
  }

  static Never _badOptions() => throw const FormatException(
    'Chess options are opponent bot or two, level 1–10 and side white, black or random',
  );

  /// `level1` … `level10` against the bot; null for two players, whose games record nothing
  /// (sheet §2, E3).
  @override
  String? statsKey(ChessOptions o) => switch (o.opponent) {
    ChessOpponent.bot => 'level${o.level}',
    ChessOpponent.two => null,
  };

  @override
  ChessDeal deal(ChessOptions o, int seed) => ChessDeal.dealt(o, seed);

  @override
  Object? encodeDeal(ChessDeal d) => d.encode();

  @override
  ChessDeal decodeDeal(Object? json) => ChessDeal.decode(json);

  /// The start position, with the bot's first move already played when the deal has one
  /// (sheet §4). Throws [FormatException] when [deal] doesn't fit [o]: an empty deal against
  /// the bot or a bot deal for two players, a side other than a fixed Your side, or a first
  /// move that isn't legal.
  @override
  ChessState start(ChessOptions o, ChessDeal deal) {
    final side = deal.side;
    final fits = switch (o.opponent) {
      ChessOpponent.two => side == null,
      ChessOpponent.bot =>
        side != null &&
            (o.side == ChessSidePick.random || o.side.name == side.name),
    };
    if (!fits) {
      throw const FormatException('The deal does not fit the options');
    }
    final board = Board(
      startSquares,
      whiteToMove: true,
      castling: allCastling,
      enPassant: -1,
      quiet: 0,
    );
    final state = ChessState.of(board, human: side);
    final first = deal.first;
    if (first == null) return state;
    if (!isLegal(state, first)) {
      throw const FormatException('The bot\'s first move is not legal');
    }
    return apply(state, first);
  }

  /// The code is the move itself (sheet §5).
  @override
  int encodeMove(ChessMove m) => m.code;

  @override
  ChessMove? decodeMove(int code) => ChessMove.decode(code);

  /// The full rules of chess for the side to move (sheet §5); nothing once the game is over.
  @override
  bool isLegal(ChessState s, ChessMove m) {
    if (!m.isValid || _drawnByRule(s)) return false;
    final count = s.toBoard().generate(_moves, 0);
    for (var i = 0; i < count; i++) {
      if (_moves[i] & moveCodeMask == m.code) return true;
    }
    return false;
  }

  /// Every legal move of the side to move, none once the game is over: where the screen
  /// shows its dots.
  List<ChessMove> legalMoves(ChessState s) {
    if (_drawnByRule(s)) return const [];
    final count = s.toBoard().generate(_moves, 0);
    return [
      for (var i = 0; i < count; i++)
        ChessMove.decode(_moves[i] & moveCodeMask)!,
    ];
  }

  /// Plays a move that [isLegal] allowed, on one copy of the board. The history chain grows
  /// by one node, or starts over after a capture, a pawn move or a lost castling right.
  @override
  ChessState apply(ChessState s, ChessMove m) {
    final board = s.toBoard();
    board.make(board.withFlags(m.code));
    final irreversible = board.quiet == 0 || board.castling != s.castling;
    return ChessState(
      // The board is this call's own copy, so the new state may keep its squares.
      board: board.squares,
      whiteToMove: board.whiteToMove,
      castling: board.castling,
      enPassant: board.enPassant,
      quiet: board.quiet,
      human: s.human,
      history: PositionHistory(board.key, irreversible ? null : s.history),
      ply: s.ply + 1,
      lastMove: m,
    );
  }

  /// Against the bot: won when the bot is mated, lost when the player is; two players: won
  /// when either side is mated. Every other end is drawn (sheet §6).
  @override
  Outcome outcome(ChessState s) => switch (ending(s)) {
    null => Outcome.playing,
    ChessEnd.checkmate =>
      s.human != null && (s.human == ChessSide.white) == s.whiteToMove
          ? Outcome.lost
          : Outcome.won,
    _ => Outcome.drawn,
  };

  /// How the game in [s] ended, or null while it goes on. When two ends meet, the first of
  /// [ChessEnd] counts: a mate on the hundredth quiet ply is still a mate.
  ChessEnd? ending(ChessState s) {
    final board = s.toBoard();
    if (board.generate(_moves, 0) == 0) {
      return board.inCheck ? ChessEnd.checkmate : ChessEnd.stalemate;
    }
    if (notEnoughPieces(s.board)) return ChessEnd.notEnoughPieces;
    if (s.history.repetitions >= 2) return ChessEnd.repetition;
    if (s.quiet >= 100) return ChessEnd.fiftyMoves;
    return null;
  }

  /// Whether the side to move is in check: the screen marks the king.
  bool inCheck(ChessState s) => s.toBoard().inCheck;

  /// FNV-1a in exactly the order of sheet §3, because saves store the result: the 64 squares,
  /// then the side to move (0 White, 1 Black), castling, en passant + 1, `quiet` capped at
  /// 100, and how often the position occurred before.
  @override
  int hash(ChessState s) {
    var h = const Fnv32();
    for (final piece in s.board) {
      h = h.byte(piece);
    }
    return h
        .byte(s.whiteToMove ? 0 : 1)
        .byte(s.castling)
        .byte(s.enPassant + 1)
        .byte(min(s.quiet, 100))
        .byte(s.history.repetitions)
        .value;
  }

  static bool _drawnByRule(ChessState s) =>
      notEnoughPieces(s.board) || s.history.repetitions >= 2 || s.quiet >= 100;
}

/// Whether neither side has the pieces to mate (sheet §6): king against king, king and one
/// knight or bishop against king, or king and bishop against king and bishop with both
/// bishops on squares of one colour. Only these, exactly as the sheet lists them.
bool notEnoughPieces(List<int> board) {
  var knights = 0;
  final bishops = [0, 0];
  var bishopColours = 0;
  for (var square = 0; square < 64; square++) {
    final piece = board[square];
    switch (piece & 7) {
      case pawn || rook || queen:
        return false;
      case knight:
        knights++;
      case bishop:
        bishops[piece >> 3]++;
        bishopColours |= 1 << ((fileOf(square) + rankOf(square)) & 1);
    }
  }
  final minors = knights + bishops[0] + bishops[1];
  return minors <= 1 ||
      (knights == 0 &&
          bishops[0] == 1 &&
          bishops[1] == 1 &&
          bishopColours != 3);
}
