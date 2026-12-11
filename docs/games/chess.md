# Game sheet — Chess (`chess`)

The choices this game makes within [docs/ARCHITECTURE.md](../ARCHITECTURE.md). Agents
implementing it follow this sheet; changing a choice needs the product owner's approval.

Status: **draft** (2026-12-11), for the product owner's approval. Game Nº 4 of the collection.
§1–§7 and §13 lock what saves and replays depend on; §8 (the bot) is tuned by playing; §11
(screen) is an outline that the look section (docs/look.md §13.4) fills in. Records our
implementation choices only; the rules of chess (FIDE Laws of Chess) are not repeated here, but
everything a replay or a save depends on is.

**What players get, in one paragraph.** Plain chess on one phone: against the bot at a level
from 1 to 10, or two players taking turns. Tap a piece (or pick it up and drag it) and dots show
where it may go. The last move and a king in check are marked. No clock, no move list, no
analysis, no hints, no review after the game (PO, 2026-12-11). The bot plays like a person at
its level: it never plays a bad move on purpose; it is weaker because it sees less (§8). Undo
takes back your move and the bot's reply. Games against the bot count in the statistics per
level; two-player games don't.

---

## 1. Identity

| Field | Value |
|-------|-------|
| id | `chess` (never changes) |
| Display name | "Chess" (ARB key `chessTitle`) |
| rulesVersion | 1 |

## 2. Options and stats keys

| Option | Values | Default |
|--------|--------|---------|
| Opponent | Bot / 2 players | Bot **[C1]** |
| Level | 1–10 (bot only) | 3 **[C2]** |
| Your side | White / Black / Random (bot only) | White **[C3]** |

- Options belong to a game and apply at once (D67), as in the other games: a game not being
  played (fresh, or over) starts again with them; a game being played asks first, and Cancel
  keeps it, the change waiting for the next game. Level and Your side are hidden in the
  settings menu while Opponent is 2 players.
- **Options JSON:** exactly `{"opponent": "bot", "level": 3, "side": "white"}`, with
  `opponent` `"bot"` or `"two"`, `level` an integer 1–10, `side` `"white"`, `"black"` or
  `"random"`. All three are always present (a 2-player game keeps the last level and side, so
  switching back restores them). Anything else is a `FormatException`.
- **Stats keys** (fixed): `level1` … `level10`. Per key: played, won, drawn (E2, §12); **no
  best time** (how fast a game against a bot was won says nothing). Your side is not part of
  the key. **Two-player games record nothing** (PO, 2026-12-11): `statsKey` returns null (E3).

## 3. State layout (`core`)

- **Squares** are numbered `rank * 8 + file`, 0–63: a1 = 0, b1 = 1, …, h1 = 7, a2 = 8, …,
  h8 = 63. This numbering is part of the move codes and fixed forever.
- **Pieces:** 0 = empty; white pawn, knight, bishop, rook, queen, king = 1–6; black = 9–14
  (8 + the type).
- **State:**
  - `board`: `Uint8List(64)`, the piece on each square.
  - `whiteToMove`.
  - `castling`: 4 bits, white king side, white queen side, black king side, black queen side
    (bit 0–3). A right is lost for good when the king or that rook moves, or the rook is
    captured on its home square.
  - `enPassant`: the square a pawn just passed over in a double step, or −1. Set only when a
    pawn of the side to move stands next to the pawn that moved (a pinned pawn counts: it is a
    rule of the position, not of legality).
  - `quiet`: plies since the last capture or pawn move (fifty-move rule, §6).
  - `human`: the player's side against the bot, or none in a 2-player game; copied from the
    deal by `start` (`outcome` needs it, §6).
  - `history`: the position keys since the last capture, pawn move or loss of a castling right
    (nothing before such a move can repeat), as an immutable chain that each new state extends
    by one node and shares with the state before it.
- **Position key** (repetition and the bot): 64-bit Zobrist key over board, side to move,
  castling rights and en-passant square. The key table is made once from `Rng` with a fixed
  seed and frozen by a test vector. (Dart `int` is 64-bit on Android and iOS; the app has no
  web build.)
- **Size:** about 100 bytes per state plus one 16-byte chain node per move. `apply` copies
  `board` (64 bytes); everything else is a few ints.
- **Hash** (`Rules.hash`): the engine's `Fnv32` over the 64 board bytes, then one byte each:
  side to move, castling, en-passant square + 1 (0 = none), `quiet` (capped at 100), and how
  often the current position occurred before (0, 1 or 2). Those are all the fields that decide
  legality and the outcome.

## 4. Deal

Chess has no random position. What the deal holds is the game's random choices, made once from
`Rng(seed)`:

- **2 players:** nothing. The deal is empty: JSON `{}`.
- **Bot**, drawn in this order:
  1. the player's side, `nextInt(2)` (0 = White), only when Your side is Random;
  2. `bot`: `nextUint32()`, the bot's own seed for this game (its blind spots and its taste,
     §8.2, §8.4);
  3. when the bot has White, its **first move**: one of e4, d4, c4, Nf3 by `nextInt(4)` at
     levels 4–10; levels 1–3 also from e3, d3, Nc3, g3 (`nextInt(8)`) **[C13]**.

  JSON: `{"side": "white", "bot": 3141592653}` or `{"side": "black", "bot": 3141592653,
  "first": 1804}` (1804 = e2–e4, §5).
- **`start(options, deal)`:** the standard starting position; with `first`, that move is
  already played, so the player is to move. A deal that doesn't fit its options (an empty deal
  with Opponent Bot, a side that contradicts a fixed Your side, a `first` with the player on
  White or missing with the player on Black, a `first` that is not a legal first move) is a
  `FormatException`.
- **Why the bot's first move is in the deal:** the game stays Fresh (ARCHITECTURE §6) until the
  player's own first move, so leaving before it costs no lost game, exactly as playing White;
  and Undo has nothing of the player's to take back before it.
- **Seeds:** each new game takes a new random seed, which is never shown (D50). Repeats don't
  matter in chess: the game is the moves, not the deal.

## 5. Moves and encoding

- **One `int`:** bits 0–5 the from-square, bits 6–11 the to-square, bits 12–14 the promotion
  piece (0 none, 1 knight, 2 bishop, 3 rook, 4 queen). Every valid code is below 2^15.
  Examples: e2–e4 = `1804`, g1–f3 = `1350`, white castles king side (e1–g1) = `388`, e7–e8
  promoting to a queen = `20276`.
- **Castling** is the king's move of two files (e1–g1, e1–c1, e8–g8, e8–c8); the rook moves as
  part of it. **En passant** is the pawn's diagonal move to the `enPassant` square; the captured
  pawn goes as part of it.
- **`decodeMove`** returns null for a code below 0 or from 2^15, from = to, or a promotion
  value 5–7.
- **Legality** (`isLegal`): the full rules of chess for the side to move: its own piece, a move
  that piece makes, never leaving its own king in check; castling only with the right, empty
  squares between, and the king not in check, not passing through and not landing on an
  attacked square; en passant only onto `enPassant`; a promotion piece exactly when a pawn
  reaches the last rank. Nothing is legal once the game is over.
- **One undo group** = one move. The player's move and the bot's reply are two groups (§9).

## 6. Game end

| End | Rule |
|-----|------|
| Checkmate | The side to move is in check and has no legal move |
| Stalemate | The side to move is not in check and has no legal move: draw |
| Repetition | The same position (position key, §3) a third time: draw, **automatically**, nobody claims it **[C4]** |
| Fifty moves | 100 plies (`quiet`) without a capture or pawn move: draw, automatically **[C4]** |
| Not enough pieces | King against king, king and bishop or king and knight against king, king and bishop against king and bishop with both bishops on squares of one colour: draw |

FIDE makes the third repetition and the fifty-move rule a claim; we end the game for the
player, so nobody needs to know the rule exists.

- **Outcome** (needs `Outcome.drawn`, E1): against the bot, `won` when the bot is mated,
  `lost` when the player is mated, `drawn` for the rest. Two players: `won` when either side is
  mated (the screen says who), `drawn` for the rest; nothing is recorded.
- **Resigning** is New game while playing: abandoned, so played + lost after the confirmation
  (ARCHITECTURE §6); the confirmation says so. No draw offers; the bot never resigns or offers
  a draw.

## 7. Events

| Event | Sound (docs/look.md §11; no new clips unless the look task asks) |
|-------|-------|
| `moved(from, to)` | place |
| `captured(square, piece)` | place (the capture's own sound is a look question) |
| `castled` | place |
| `promoted(square, piece)` | flip |
| `check` | none of its own; the king's mark shows it |
| `ended(result)` | win when the player won (or anyone, in 2 players); none for a loss or draw |

A new game plays `deal`. An illegal drop or tap never reaches `Session.play`: the piece slides
back or the square shakes, with the "can't" sound, as in Solitaire.

## 8. The bot

### 8.1 The one rule

**The bot always plays the move it believes is best. It never decides to play a bad move.**
A lower level is weaker only because it **sees less**: it looks fewer moves ahead, it
overlooks some moves (its own and yours), and it has a rougher sense of a quiet position. So its
mistakes are a person's mistakes: it walks into a bishop move from across the board that it
didn't notice, misses a knight fork, keeps a piece on a poor square; but it takes a piece you
leave hanging in front of it, and it answers a threat it has seen (PO, 2026-12-11: no "three good
moves, then a bad one").

The idea is the one of the Phalanx engine's easy levels; the code is our own.

### 8.2 What it overlooks

When the bot weighs a position, it first decides which of the legal moves there it "sees".
Each move gets a chance of being overlooked from what makes a move easy or hard to spot:

| Easier to see | Harder to see |
|---|---|
| Captures, more so the bigger the prize and the shorter the move | Long moves (a bishop, rook or queen across the board) |
| Taking the piece that just moved; recapturing on the same square | Knight moves, retreats most of all |
| Checks | Backward moves |
| Moving a piece that is attacked | Quiet moves far from where the last moves happened |
| Moves near the last move, and moves of the piece that just moved | Promoting to anything but a queen |

- **Always seen, at every level:** taking the piece that just moved; taking an undefended piece,
  or one worth more than the taker, from at most two squares away; and every move while in
  check (anyone in check looks at all the ways out). These are the moves the product owner
  called "instantly obvious". Because this holds for your replies too, the bot never leaves the
  piece it just moved where it can simply be taken: its losses come from what is harder to see
  (a defender moved away, a long-range attack, a fork).
- **It works on your moves too**, inside its look-ahead: a reply it overlooks is a reply it
  doesn't fear. That is where its real blunders come from: a move that would be fine if your
  bishop weren't there.
- **Consistent within a game:** the chance is rolled from the game's `bot` seed, the position
  key and the move, so in the same position the bot overlooks the same moves on every line it
  thinks through, and the next game has other blind spots. A test can repeat any game exactly.
- The chance falls with the level; at level 10 nothing is overlooked.

### 8.3 How far it looks

- Alpha-beta search with iterative deepening, limited by a **node budget** per level, not a
  clock: `core` has no time, and a budget makes every move reproducible in tests. The deepest
  level is sized so a mid-range phone answers within about 2 s (measured on the emulator and
  a phone, as Minesweeper's cap was).
- After the last move it looks at, it follows captures until the position is quiet
  (quiescence). Levels 1–4 follow only the exchange on the square of the last move (taking the
  piece that just moved, and recaptures there), so they misjudge exchanges spread over several
  squares, as beginners do. The blind spots apply here too, apart from the always-seen moves.

### 8.4 How it judges a position

- **Material is always exact:** pawn 100, knight 320, bishop 330, rook 500, queen 900. No
  noise on material, ever: a free queen is always worth a queen.
- **Position** (piece placement, king safety, pawn structure, mobility) counts more as the level
  rises. Weak levels play by what a beginner knows: take things, give checks, bring pieces out,
  go for the centre.
- **Taste:** the `bot` seed tilts the positional weights a little per game (more pawn pushes,
  an early queen, a liking for trades), so two games at one level don't play alike. Levels 1–3
  also get a little noise on the positional score, rolled per position like the blind spots and
  far below a pawn. Never on the material.
- **No rescue rule.** The bot never second-guesses its choice with a stronger search ("veto
  the blunder"): the always-seen moves (§8.2) already keep the plain giveaways out, and a veto
  would make the levels hard to reason about.

### 8.5 Pace

The bot takes at least about 0.5–1.5 s per move even when it knows at once: shorter for forcing
moves (a recapture, a way out of check), longer in quiet positions. It never snaps back like a
machine. The wait is the screen's, not the search's: the save and the move are the same either
way.

### 8.6 Levels

Start values, tuned by playing (§13 ladder, then the product owner's play notes). The app shows
only the number; no rating is claimed.

| Level | Looks ahead (plies) | Overlooks | Position sense |
|-------|---------------------|-----------|----------------|
| 1 | 1 | many quiet moves and most of your threats | takes, checks, centre |
| 2–3 | 2 | often | basic development |
| 4–5 | 3 | sometimes | most terms |
| 6–7 | 4 | now and then | full |
| 8–9 | 5 | rarely | full |
| 10 | as deep as the budget allows (about 6 or more) | never | full |

### 8.7 Honest limits

- There is no exact recipe for a human bot. The best known one (Maia, a neural network
  trained on millions of human games) is megabytes and needs a network runtime: not for this
  app. Overlooking moves the way people do is small and is known to feel far more natural than
  random blunders, but it needs tuning by playing: expect a few rounds of play notes.
- The research behind §8.2's table is thin and indirect (studies on how experts and novices see
  the board, not on these exact features); "backward moves are overlooked" is a players' rule
  of thumb, not a measurement. The table's features and their weights are tunable guesses,
  judged by the ladder and by play.
- Stockfish's own "skill levels" (also what lichess's levels use) pick at random among the
  near-best moves without any sense of what is easy to see; that is the behaviour the product
  owner disliked, and we don't copy it.
- Level 10 plays like a decent club player, not a master; a strong player will beat it.
- **Where it lives:** `core/lib/games/chess/bot/`, pure Dart (no time, randomness only through
  `Rng`), started by the app in an isolate it can stop (leaving, Undo, New game).

## 9. Input

- **Select:** tap one of your pieces: it lifts slightly and every square it may go to shows a
  dot, a capture a ring (PO, 2026-12-11). Tap a dot to move there; tap another of your pieces to
  switch; tap the piece again or an empty square without a dot to drop the selection.
- **Drag [C8]:** pick a piece up and drag it; the dots show while dragging; drop on a legal
  square to move, anywhere else and it slides back. Drags stay out of the system back-gesture
  zones, as in Solitaire.
- **Promotion [C7]:** a pawn reaching the last rank opens a small picker over that square:
  queen, rook, bishop, knight. Tapping outside it cancels the move. No auto-queen setting.
- **While the bot thinks:** the board takes no moves (no premoves); a thinking mark shows on
  its side. Undo and New game still work and stop the search.
- **Undo [C5]:** against the bot it takes back the bot's last reply and your move (two groups),
  or, while the bot is still thinking, stops it and takes back your move. It never takes back
  the bot's first move from the deal (§4). Two players: one move at a time. Unlimited; not after
  the game has ended (ARCHITECTURE §6).
- **Board orientation [C9]:** against the bot, the player's side is at the bottom. Two players:
  White at the bottom, nothing turns (PO, 2026-12-11).

## 10. Lifecycle

- Fresh until the player's first move (2 players: White's first move); then Playing.
- Won, lost or drawn per §6; the result is recorded per ARCHITECTURE §6, once the save that ends
  the game has landed.
- If the app is closed while the bot is thinking, the save holds the player's move; on
  resume the bot thinks again (the same move, §8.2).
- The play clock runs as in the other games but shows nowhere: no time on the result card and no
  best time (§2).

## 11. Screen and layout

The look of the board and pieces (colours, the drawn piece set, dots, last-move tint, the check
mark, the coordinates, the picker, the result) goes into docs/look.md §13.4, picked by the
product owner from drawn options, before the UI is built. This is only what is where.

- **Portrait,** top to bottom: Home chip, the title with "Level 3" or "2 players" under it, the
  stats and settings chips (as Solitaire); a thin row for the top side (who: "Bot" or
  "Black", the captured pieces, the material difference such as "+2", the thinking mark); the
  board, square, full width minus the margins; the same row for the bottom side; Undo and New
  game in the bottom corners, as in Solitaire. Fits 360 × 640.
- **Landscape:** the board at full height between the rails; the two side rows go into the
  rails (top side's in the right rail, bottom side's in the left).
- The board is **one `CustomPainter`** with one gesture detector; a touch maps to a square by
  arithmetic. Pieces are drawn from `Path`s cached per size (look.md). It repaints only when
  the state, the selection, a drag or the theme changes.
- **Motion:** a moved piece slides (about 150 ms, as card motion), a captured piece fades;
  off with reduced motion. The coordinates a–h and 1–8 are printed small on the board's edge.
- **Result card:** "You won · Checkmate", "You lost · Checkmate", "Draw · Stalemate" (or
  Repetition, Fifty moves, Not enough pieces); in 2 players "White wins · Checkmate". With the
  number of moves, no time.
- Settings menu, game rows: Opponent (Bot | 2 players); Level (1–10, a slider or − / +, as
  Minesweeper's board card); Your side (White | Black | Random); then the app rows.
- **Screen readers:** one node per square through `semanticsBuilder` ("e4, white knight",
  "e5, empty, can move here", "g8, black king, in check") with a tap action. No spoken
  announcements (D46).

## 12. Engine and app changes this game needs (PO approves E1–E3)

| # | Change | Effect on the other games |
|---|--------|---------------------------|
| E1 | `Outcome.drawn` in `core/lib/engine/rules.dart` | None: they never return it; switches over `Outcome` get the case |
| E2 | `Stats`: a `drawn` counter; `record` takes the result (won / drawn / lost); played = won + drawn + lost. JSON key `drawn` only when above 0, so existing files and older app versions read fine. The stats panel shows Drawn only for a game that can draw | None: no key `drawn` ever appears for them |
| E3 | `Rules.statsKey` returns `String?`; null = this game is not counted (2 players) | None: a method returning `String` still fits |

App side, no engine change (mapped against the code on 2026-12-11; no `switch` over `Outcome`
exists, so E1 compiles everywhere and every use must be checked by hand):

- `SessionController._changed` records `won: outcome == Outcome.won`, so a draw would count as
  a loss: it passes the three-way result instead.
- **The bot's turn:** after a player's group, when the bot is to move, the controller starts
  the bot in an isolate it can stop and plays the answer as the next group; on load it starts
  the bot again when it is the bot's turn; Undo, New game, leaving and settings changes stop it.
  Minesweeper's deal is the other isolate user, so the spawn / stop / error plumbing becomes
  shared code (rule of two); the two result handlers stay apart.
- **Undo against the bot** takes back two groups with one save and one repaint (`Session.undo`
  takes back one; calling it twice through the controller would save and draw twice).
- The New game and settings confirmations say "It will count as lost": a 2-player game, which
  counts nothing, gets the same question without that sentence.
- The stats panel gets a Drawn row for chess, win rate = won / played, and no best-time row.

## 13. Tests

- **Perft** (the move generator's main proof): node counts from the Chess Programming Wiki's
  "Perft Results" page: the start position to depth 4 (197,281) and positions 2 ("Kiwipete",
  depth 3: 97,862), 3, 4, 5 and 6 to depth 3 in `check.sh`; the start position to depth 5
  (4,865,609) and the others to depth 4 in a slower run by hand (`--tags slow`). Together they
  cover castling, en passant, promotion, pins and checks.
- `decodeMove`: every code in [0, 2^15) is null or encodes back to itself.
- **Legality table:** castling (each right, through check, out of check, into check, rook
  captured on its home square), en passant (allowed only right after the double step, and not
  when it would expose the king), pinned pieces, promotion with and without a piece, anything
  after the end.
- **Game ends:** mate, stalemate, the third repetition (and none when castling rights or en
  passant differ), fifty moves, every not-enough-pieces case and a near miss of each.
- Hash: a frozen value for one start state and one mid-game state. Zobrist key-table test
  vector. No-mutation test on `apply`. Replay test.
- **Deal vectors:** fixed seeds → frozen deals per side setting and level band.
- **Golden saves** in `core/test/golden/chess/`: a game as Black against the bot, mid-game; a
  2-player game; a finished draw by repetition.
- **Bot, deterministic** (same position, level and seed → same move):
  - **The obvious moves** (PO, 2026-12-11): at every level and 100 seeds, in a set of positions,
    it takes a piece left plainly free, recaptures, gets out of check, and never moves a piece
    onto a square a pawn attacks when nothing is gained.
  - Mate in one with a check: found at every level from 2 up; level 10 also solves a fixed set
    of mates in two and simple tactics.
  - Lower levels do miss things: at level 1, over 100 seeds, it falls for a long-range bishop
    threat in a set position at least sometimes (a test of the blind spots, not of a quota).
- **Ladder** (`tool/`, not in `check.sh`): each level against the one below, 200 games with
  colours alternating and fixed seeds. Aim: about 64–70 % for the higher level (roughly 100–150
  rating points a step), never under 60 %. The same run counts every move where the bot's
  just-moved piece is taken for nothing on the next move: it must be 0 at every level. Run when
  the bot's numbers change. Self-play only tells the levels apart; how they feel is judged by
  the product owner's play.
- Everything in `check.sh` stays within about a minute.

## 14. Size

Rules and move generator, the bot and the screen aim for **≤ 150 KB** together
(ARCHITECTURE's soft target per game); the bot alone is a few tens of KB. No images (the pieces
are `Path`s), no packages, no opening book, no new sounds unless the look task asks for them.

**Own move generator, not a package [C16].** Pub.dev has `dartchess` (lichess's, GPL-3.0,
maintained, rules only), `chess` (a chess.js port, MIT/BSD, last release about three years ago,
rules only) and `bishop` (MIT, variants and a weak engine). None has a bot we could use, and the
bot needs its own fast board with position keys inside the search anyway: a package would mean
two board representations, a new dependency for the product owner to approve, and an F-Droid
scan for it. A move generator is a few hundred lines, and perft (§13) proves it.

## 15. Choices

| # | Choice | Status |
|---|--------|--------|
| C1 | Default opponent | Proposed: Bot |
| C2 | Default level | Proposed: 3 |
| C3 | Default side | Proposed: White |
| C4 | Repetition and fifty moves end the game by themselves (no claim) | Proposed: yes |
| C5 | Undo against the bot (your move and its reply) | Proposed: yes, unlimited, not after the end |
| C6 | Clock, move list, hints, analysis, review after the game | **Decided (PO, 2026-12-11):** none |
| C7 | Promotion | Proposed: a picker of four; no auto-queen setting |
| C8 | Moving pieces | Proposed: tap then tap, and drag; both always on |
| C9 | Board orientation | **Decided (PO, 2026-12-11):** two players: White at the bottom, nothing turns. Proposed: against the bot, your side at the bottom |
| C10 | Statistics | **Decided (PO, 2026-12-11):** per bot level; two-player games count nothing. Proposed: played, won, drawn; no best time |
| C11 | How the bot is weaker | **Decided (PO, 2026-12-11):** like a person, never a bad move on purpose: it overlooks moves (§8) |
| C12 | Pieces | **Decided (PO, 2026-12-11):** drawn in code in the app's style; the product owner picks from drawn options |
| C13 | Openings | Proposed: no book; the bot's first move as White from a short list (§4) |
| C14 | The bot's pace | Proposed: at least about 0.5–1.5 s per move (§8.5) |
| C15 | Move preview | **Decided (PO, 2026-12-11):** dots on the squares a selected piece may move to, a ring on captures |
| C16 | Rules code | Proposed: our own move generator, proved by perft; no package (§14) |
