# Game sheet — Minesweeper (`mines`)

The choices this game makes within [docs/ARCHITECTURE.md](../ARCHITECTURE.md). Agents
implementing it follow this sheet; changing a choice needs the product owner's approval.

Status: **approved for the engine and backend** (2026-12-07); played and approved by the product
owner, in the app's game list since 2026-12-09 (#119). §1–§9 and §11 lock what saves and
replays depend on. §10 (screen) is an outline; Phase C fills it in, together with
[docs/look.md](../look.md) §13. Game Nº 3 of the collection. Records our implementation choices
only; the general rules of Minesweeper are not repeated here, but everything a replay or a save
depends on is.

---

## 1. Identity

| Field | Value |
|-------|-------|
| id | `mines` (never changes) |
| Display name | "Minesweeper" (ARB key `minesTitle`) |
| rulesVersion | 1 |

## 2. Options and stats keys

| Option | Values | Default |
|--------|--------|---------|
| Board | a preset (below) or Custom | Easy |
| Custom size | width and height 5–40 each, mines 1 to ⌊width × height / 4⌋ (25 %) **[C1]** | — |
| No guessing | on / off **[C2]** | on |

| Preset | Width × height | Mines | Stats key |
|--------|----------------|-------|-----------|
| Easy | 9 × 9 | 10 | `easy` |
| Medium | 16 × 16 | 40 | `medium` |
| Hard | 30 × 16 | 99 | `hard` |
| Expert | 30 × 24 | 150 | `expert` |

- The first three are the classic sizes; Expert is a bigger board at Hard's density, for zooming.
- **Options are what the board is, not which button made it.** A game's options are width,
  height, mines and no-guess; a "preset" is only the app's name for four sizes. The stats key is
  the preset whose width, height and mines match exactly, otherwise `custom` (so 16 × 30 / 99 is
  custom; the screen may still show a board sideways, §10). No-guess does not change the key.
- `custom` counts played and won, and **no best time** (sizes differ). Presets keep a best time.
  Best times mix games with and without the check (accepted, D64).
- **Options JSON:** exactly `{"width": 9, "height": 9, "mines": 10, "noGuess": true}`: four keys,
  ints in the ranges above and a bool; anything else is a `FormatException`. An option added
  later treats its missing key as today's behaviour.
- Options belong to a game, and a change applies at once (D67): a game not being played (fresh,
  or over) is dealt again with them; a game being played asks first ("Start a new game with these
  settings?": it would count as lost), and Cancel keeps it, the change waiting for the next game.
  "Skip check" (§4.4) starts *this* game with `noGuess: false`; the default in settings
  stays as it is.
- The 25 % cap is final (PO, 2026-12-09): at the cap, a 40 × 40 board with 400 mines, a
  no-guess board takes a median of about 200 ms on a desktop (the `TIMING=1` budget test), and
  the slowest can take a second or more. It may never go up or down once Minesweeper is released
  (old saves must keep decoding).

## 3. State layout (`core`)

- **Cells** are numbered row by row: `index = y × width + x`, 0 ≤ index < width × height ≤ 1,600.
- **Neighbours** of a cell, always in this order: (−1,−1), (0,−1), (1,−1), (−1,0), (1,0),
  (−1,1), (0,1), (1,1) as (dx, dy), skipping those off the board. No wrap-around.
- **Board** = one `Uint8List(width × height)`, one byte per cell:

  | Bits | Meaning |
  |------|---------|
  | 0–3 | number of neighbouring mines (0–8) |
  | 4 | mine |
  | 5 | open |
  | 6 | flag |
  | 7 | always 0 (was the question mark; out, D64) |

- Also stored: `width`, `height`, `mines` (the options' count), `dealt` (the deal has its mines,
  §4.1), `opened` (open cells), `flags` (flagged cells), `exploded` (the cell index of the mine
  that ended the game, or −1).
- **Size:** the largest board is 1,600 bytes; Expert is 720.
- **Immutability:** `apply` copies the byte list once per move and changes only the copy.
- **Flood fill:** an explicit queue on that copy, no recursion.
- **Hash:** `Fnv32`, in exactly this order: `byte(width)`, `byte(height)`, `uint32(mines)`,
  `byte(dealt ? 1 : 0)`, then `byte(cell)` for every cell in index order, then
  `uint32(exploded + 1)`. `opened` and `flags` are not hashed: they follow from the cells.

## 4. Deal — made by the first tap

### 4.1 Two kinds of deal, one type

The mines can't be placed before the player taps: the first tap must open an area, and whether a
board can be solved without guessing depends on where it starts. So this game deals **on its
first move**: `MinesRules` also implements `DealsOnFirstMove` (docs/ARCHITECTURE.md §4):

- **`deal(options, seed)`** (no first move) gives the **empty deal**: no mines. `start` builds
  the closed board with `dealt = false`. On that state **every move is illegal**, so it can be
  shown and saved but never played.
- **`dealOnFirstMove(options, seed, reveal(c))`** gives the **real deal**: exactly `options.mines`
  mines, none on `c` or its neighbours (§4.2, §4.3). The app makes it off the UI thread (§4.4),
  starts a new game from it and plays `reveal(c)` as its first group.
- A first move that is not a `reveal`, or whose cell is off the board, gives the empty deal: the
  app never asks for it, and a total function must answer something.

### 4.2 Plain placement (no-guess off)

The candidate cells are every cell outside the 3 × 3 block around `c`, in index order. Then
`Rng(seed).shuffle(candidates)` and the first `mines` of them get a mine. (With the limits of §2
there are always enough candidates: at most 25 % mines, at least 16 candidates on a 5 × 5 board.)

### 4.3 No-guess placement (no-guess on)

The board must be **cleared from `c` by the solver of §4.5 without a single guess**. How the
generator gets there is free (D64 chose Simon Tatham's idea: place, solve, and when the solver is
stuck move mines inside the unsolved area, then solve again from `c`; restart from a fresh
placement when a run stops improving; our own code, ideas only). The contract is:

- exactly `mines` mines, none in the 3 × 3 block around `c`;
- the solver clears the board from `c` (the test of §11 checks every generated board);
- **deterministic:** same options, seed and first cell → same board. All randomness from one
  `Rng(seed)`;
- **no attempt limit:** it keeps going until it succeeds. The app is what stops it (Cancel,
  §4.4), by killing the isolate it runs in. So it needs no stop points or progress reports;
- **budgets** (median on the dev machine, checked in #109): Expert < 0.5 s; a 40 × 40 board at
  the cap < 3 s. If the cap board can't meet it, the cap goes down (C1).

Because saves hold the layout (§4.6), **the generator is not frozen**: it may get faster or
change later without breaking a save. Only the plain placement and the solver's rules are
tested against fixed boards.

### 4.4 Waiting for the board (app side)

- The first tap on the empty board starts the deal in its own isolate (`Isolate.spawn`, killable;
  Dart's own, no package). Taps are ignored meanwhile.
- If it takes more than ~0.5 s, a popup shows that a fair board is being made, with **Cancel**
  and **Skip check**. After ~15 s it adds: big boards with many mines take longer, fewer
  mines are faster. It never gives up on its own (D64).
- **Cancel** kills the isolate and leaves the empty board with a **new seed**, so the next tap
  doesn't repeat the same search. **Skip check** kills it and deals the same tap with
  `noGuess: false` (§2). Leaving the screen kills it too.
- The clock starts at the first group, so the wait is not play time.

### 4.5 Solver (the fair check)

Pure and deterministic. It sees only what a player sees: the board size, the total mine count,
which cells are open and their numbers. It never trusts flags. From that it finds cells that are
**certainly safe** or **certainly mines**:

1. a number whose closed neighbours equal its missing mines (all mines), or whose known mines
   equal its number (the rest safe);
2. two numbers whose closed neighbours overlap, one a subset of the other (the difference holds
   the difference of their counts);
3. exact enumeration of the border (closed cells next to a number), per connected group, with
   the **total mine count**: a cell is certain when it is the same in every arrangement that
   fits all numbers and leaves a mine count the other closed cells can hold. This is what
   removes the end-game 50/50s.

Step 3 has a work limit; past it, that step makes no deduction. **Sound before complete:** it may
never call a cell safe that could be a mine. Missing a deduction only makes generation slower.
"Cleared from `c`" means: open `c` (with flood fill), then repeat: open every certainly safe cell,
until every safe cell is open (cleared) or nothing new is certain (stuck). Not a hint feature
(not now).

### 4.6 Saved as the mines

- **Deal JSON:** the mine cells as a list of ints in increasing order, e.g. `[3, 17, 40, …]`; the
  empty deal is `[]`. `decodeDeal` accepts a strictly increasing list of ints in 0–1,599 and
  nothing else (`FormatException`).
- `start` also checks the deal against the options: every cell below width × height, and the
  count either 0 or exactly `mines`. Otherwise it throws `FormatException` (only a decoded deal
  can be wrong; `SaveCodec` refuses such a save, docs/ARCHITECTURE.md §4).
- The save keeps the seed only to make the next deal from (any random seed; there is no walk
  through a table as in Solitaire).

## 5. Moves and encoding

| Kind (bits 0–1) | Code | Meaning |
|-----------------|------|---------|
| 0 `reveal(cell)` | `cell << 2` | Open a closed, unflagged cell |
| 1 `flag(cell, on)` | `1 \| cell << 2 \| on << 13` | Put a flag on a closed cell (`on` = 1) or take it off (0) |
| 2 `chord(cell)` | `2 \| cell << 2` | Open the neighbours of an open number whose flags are all placed |
| 3 | — | never a valid move |

- **One `int`:** bits 0–1 kind, bits 2–12 cell (valid 0–1,599), bit 13 `on` (only for `flag`).
  Every valid code is in [0, 2^14). Examples: reveal cell 40 = `160`, flag on cell 40 = `8353`,
  flag off cell 40 = `161`, chord cell 40 = `162`.
- **One code per move.** `decodeMove` returns null for: a code below 0 or from 2^14; kind 3; a cell
  above 1,599; bit 13 set on `reveal` or `chord`.
- **Legality** (`isLegal`), on top of that: the cell is on the board; `dealt` is true; the game is
  still playing (`exploded` is −1 and not won). Then:
  - `reveal`: the cell is closed and not flagged.
  - `flag(on)`: the cell is closed and not flagged; `flag(off)`: the cell is flagged. There is no
    limit on flags (the mines-left counter can go below zero, as in the classic game).
  - `chord`: the cell is open, its number is ≥ 1, exactly that many neighbours are flagged, and at
    least one neighbour is closed and not flagged.
- **`reveal`** opens the cell. A mine: `exploded` = that cell, the game is lost. Otherwise, if its
  number is 0, flood fill opens its neighbours, and on from every 0 reached; **flagged cells are
  never opened** by the flood (a flag there is wrong; the player takes it off).
- **`chord`** reveals every closed, unflagged neighbour in neighbour order, each with flood fill.
  If any is a mine, all of them are still opened and `exploded` = the mine with the lowest index.
- **Won** when `opened` = width × height − mines. **Lost** when `exploded` ≥ 0.
- **One undo group** = one move. This game has no auto-moves and no undo (§9).

## 6. Events

A pure `events(before, after)`, like Solitaire's. Sounds only, no spoken announcements (D46);
the clips are the existing ones (docs/look.md §11) until the PO asks for a new one.

| Event | Sound |
|-------|-------|
| `revealed(count)`: one cell | `flip` |
| `revealed(count)`: more than one (an area) | `deal` |
| `flagged(cell, on)` | `place` |
| `exploded(cell)` | `cant` (a real "boom" only if the PO wants one); the move's only event, no `revealed` with it |
| `won` | `win` |

## 7. Input

- **Tap** = reveal. **Long-press** = flag on/off (short vibration). **Tap on an open number** =
  chord, when legal; otherwise nothing.
- A **flag-mode chip** swaps tap and long-press.
- Before the deal (`dealt` false) a tap reveals and starts the deal (§4.4), also in flag mode
  (nothing can be flagged yet). Long-press does nothing yet.
- **No double-tap** (docs/ARCHITECTURE.md §8). **Pinch-zoom and pan** (Flutter's
  `InteractiveViewer`); a finger that pans or pinches never also taps.
- The board is **one `CustomPainter`** with one gesture detector; a tap position maps to a cell
  by arithmetic.

## 8. Automation

None, apart from the flood fill, which is part of the reveal itself.

## 9. Lifecycle

- **Fresh** = the empty board (no deal yet). New game deals a new empty board; nothing is
  recorded. A save of a fresh game holds the empty deal.
- **Playing** from the first group, which is the first `reveal`. The clock starts there.
- **Lost** when a mine is opened: all mines and wrong flags are shown, no further moves.
- **Won** when every safe cell is open; the screen shows the remaining mines flagged (display
  only; the state is not changed).
- **Undo: none** (the toolbar hides Undo for this game).
- **Abandoned:** New game while playing asks first and counts as played and lost
  (docs/ARCHITECTURE.md §6).

## 10. Screen and layout (outline; Phase C)

- Status: mines left (mines − flags, may go negative), time, New game, settings, stats.
- The layout shows the board the way that gives the biggest cells (a 30 × 16 board stands upright
  in portrait); that's only a mapping in the layout, `core` doesn't change. It starts fitted to the
  screen; zoom goes in until a cell is about 44 dp.
- Look: docs/look.md §13.2 (a classic gapless grid on a rounded board, stone table, D66). Each number has its own strong
  colour, readable by colour alone, and the numeral as a second cue, so colour is never the only one.
- Screen readers: one semantics node per cell with its state and a tap action (labels, not
  announcements).
- The waiting popup (§4.4), the lost state, the win card with time and board size, the custom-size
  picker, the cover (Nº 3).

## 11. Tests

- Options: JSON round trip; every bad shape and out-of-range value is a `FormatException`; stats
  keys for the four presets, a sideways preset and a custom board.
- Deal: the empty deal; plain placement vectors (fixed seed + first cell → fixed mine list);
  exact mine count and a free 3 × 3 around the first cell, on boards of every shape incl. corners
  and the 5 × 5 minimum; determinism; `decodeDeal` and `start` refusing bad deals.
- No-guess: for many seeds on every preset and on the cap board, the solver clears the
  generated board from the first cell; the timing budgets of §4.3 (time-boxed, ≤ ~1 min).
- Solver: known positions (each rule; end-game positions only the total mine count solves;
  real 50/50s it must refuse); **soundness** by brute force on small random boards: every
  cell it calls safe is safe in every arrangement that fits.
- Rules: every move kind legal and illegal (incl. everything on the empty deal); flood fill on
  known boards, a board with no 0s and a huge open area; flagged cells stop the flood; chord with
  right and wrong flags and two mines; win and loss; no-mutation test on `apply`; `decodeMove`
  round trip and the codes of §5.
- Golden saves (append-only, as Solitaire's): a fresh game, a mid-game, a won and a lost game.

## 12. Size

Soft target: ≤ 150 KB for logic + UI. No assets beyond the existing sounds.

## 13. Choices

| # | Choice | Decided |
|---|--------|---------|
| C1 | Custom limits | 5–40 per side, ≤ 25 % mines (D64; final 2026-12-09, measured) |
| C2 | Boards that never need a guess | In: a setting, on by default; "Skip check" per game (D64) |
| C3 | Question marks | Out (D64) |
| C4 | First tap | Always opens an area (a free 3 × 3) |
| C5 | Undo | None |
| C6 | Same board again | Later (a deal is already a mine list, so it needs no format change) |
| C7 | Display name | "Minesweeper" |
