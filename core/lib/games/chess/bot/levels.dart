/// The bot's ten levels (docs/games/chess.md §8.8): every number that makes one level differ
/// from another, in one table. Start values, tuned by the ladder (#150) and by the product
/// owner's play; changing them never breaks a save, because saves hold moves.
library;

/// What one level of the bot does.
final class BotLevel {
  const BotLevel({
    required this.level,
    required this.depth,
    required this.budget,
    required this.overlook,
    required this.seesMateInOne,
    required this.margin,
    required this.bookChance,
    required this.bookDepth,
    required this.placement,
    required this.judgement,
    required this.noise,
    required this.fullQuiescence,
    required this.checkBonus,
    required this.prune,
  });

  /// 1–10.
  final int level;

  /// How many plies it looks ahead at most (sheet §8.8 "Looks ahead").
  final int depth;

  /// The most positions it may visit for one move (sheet §8.4): a count, never a clock, so a
  /// move is the same on every device. Sized for a mid-range phone, taken as visiting some
  /// 250,000 a second: about 2 s for level 10 and 1 s at most for the others. Levels 1–8
  /// finish their depth well within it in any ordinary position; level 9 finishes its sixth
  /// ply in the simpler ones and falls back to its fifth in the rest.
  final int budget;

  /// How easily it overlooks a move (sheet §8.2), as the log-odds in sixteenths that it
  /// overlooks a plain quiet move: 0 is one in two, -16 about one in four. Each move's own
  /// features (`overlook.dart`) shift it. Null: it overlooks nothing (levels 8–10).
  final int? overlook;

  /// Whether a move of its own that mates at once is always seen, from level 2 (sheet §13,
  /// "mate in one with a check: found at every level from 2 up"), wherever its search meets
  /// it. Its opponent's mates are seen or overlooked like any move (§8.2): a check is easier
  /// to see, but a beginner can still walk into a mate.
  final bool seesMateInOne;

  /// Near-best picks (sheet §8.3): it may play any move that its search scores at most this
  /// many centipawns below its best. 0: always its best.
  final int margin;

  /// Book use (sheet §8.6): the per cent chance that it plays from the book on a move where it
  /// can, and the last ply of the game it may play from it.
  final int bookChance;
  final int bookDepth;

  /// How much piece placement (the piece-square tables: development, the centre) and the
  /// finer judgement (mobility, pawn structure, king safety) count, in per cent of the full
  /// evaluation (sheet §8.5: position counts more as the level rises, fully from level 6).
  final int placement;
  final int judgement;

  /// Half the width of the per-position noise on the positional score, in centipawns
  /// (levels 1–3, far below a pawn; never on material).
  final int noise;

  /// Whether quiescence follows every capture, or only the exchange on the square of the last
  /// move (levels 1–4, sheet §8.4).
  final bool fullQuiescence;

  /// A small liking for giving check, in centipawns, at the levels that play by what a
  /// beginner knows (sheet §8.5).
  final int checkBonus;

  /// Whether the search reduces late quiet moves (late move reductions), takes deeper table
  /// entries and counts repetitions inside its own lines. Only for level 10: all three make a
  /// score depend on the search window or the way it came to a position, so with them the
  /// scores of near-best picks would no longer be exact (sheet §8.3).
  final bool prune;
}

/// Book depth that means "as far as the book goes".
const wholeBook = 1 << 20;

/// The levels, 1 first (sheet §8.8). Overlook -16 is about one quiet move in four, -32 about
/// one in nine, -48 about one in twenty.
const botLevels = [
  BotLevel(
    level: 1,
    depth: 1,
    budget: 20000,
    overlook: 0,
    seesMateInOne: false,
    margin: 0,
    bookChance: 25,
    bookDepth: 2,
    placement: 100,
    judgement: 0,
    noise: 12,
    fullQuiescence: false,
    checkBonus: 20,
    prune: false,
  ),
  BotLevel(
    level: 2,
    depth: 2,
    budget: 40000,
    overlook: -8,
    seesMateInOne: true,
    margin: 0,
    bookChance: 30,
    bookDepth: 3,
    placement: 100,
    judgement: 20,
    noise: 8,
    fullQuiescence: false,
    checkBonus: 15,
    prune: false,
  ),
  BotLevel(
    level: 3,
    depth: 2,
    budget: 40000,
    overlook: -14,
    seesMateInOne: true,
    margin: 0,
    bookChance: 40,
    bookDepth: 4,
    placement: 100,
    judgement: 35,
    noise: 4,
    fullQuiescence: false,
    checkBonus: 10,
    prune: false,
  ),
  BotLevel(
    level: 4,
    depth: 3,
    budget: 80000,
    overlook: -22,
    seesMateInOne: true,
    margin: 0,
    bookChance: 50,
    bookDepth: 5,
    placement: 100,
    judgement: 50,
    noise: 0,
    fullQuiescence: false,
    checkBonus: 0,
    prune: false,
  ),
  BotLevel(
    level: 5,
    depth: 3,
    budget: 100000,
    overlook: -28,
    seesMateInOne: true,
    margin: 80,
    bookChance: 60,
    bookDepth: 6,
    placement: 100,
    judgement: 75,
    noise: 0,
    fullQuiescence: true,
    checkBonus: 0,
    prune: false,
  ),
  BotLevel(
    level: 6,
    depth: 4,
    budget: 200000,
    overlook: -38,
    seesMateInOne: true,
    margin: 60,
    bookChance: 70,
    bookDepth: 8,
    placement: 100,
    judgement: 100,
    noise: 0,
    fullQuiescence: true,
    checkBonus: 0,
    prune: false,
  ),
  BotLevel(
    level: 7,
    depth: 4,
    budget: 200000,
    overlook: -50,
    seesMateInOne: true,
    margin: 45,
    bookChance: 80,
    bookDepth: 10,
    placement: 100,
    judgement: 100,
    noise: 0,
    fullQuiescence: true,
    checkBonus: 0,
    prune: false,
  ),
  BotLevel(
    level: 8,
    depth: 5,
    budget: 220000,
    overlook: null,
    seesMateInOne: true,
    margin: 30,
    bookChance: 90,
    bookDepth: 12,
    placement: 100,
    judgement: 100,
    noise: 0,
    fullQuiescence: true,
    checkBonus: 0,
    prune: false,
  ),
  BotLevel(
    level: 9,
    depth: 6,
    budget: 200000,
    overlook: null,
    seesMateInOne: true,
    margin: 15,
    bookChance: 95,
    bookDepth: 14,
    placement: 100,
    judgement: 100,
    noise: 0,
    fullQuiescence: true,
    checkBonus: 0,
    prune: false,
  ),
  BotLevel(
    level: 10,
    depth: 64,
    budget: 500000,
    overlook: null,
    seesMateInOne: true,
    margin: 0,
    bookChance: 100,
    bookDepth: wholeBook,
    placement: 100,
    judgement: 100,
    noise: 0,
    fullQuiescence: true,
    checkBonus: 0,
    prune: true,
  ),
];

/// The level numbered [level], 1–10.
BotLevel botLevel(int level) {
  if (level < 1 || level > botLevels.length) {
    throw RangeError.range(level, 1, botLevels.length, 'level');
  }
  return botLevels[level - 1];
}
