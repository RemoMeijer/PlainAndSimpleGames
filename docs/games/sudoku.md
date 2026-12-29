# Game sheet — Sudoku (`sudoku`)

The choices this game makes within [docs/ARCHITECTURE.md](../ARCHITECTURE.md). Agents
implementing it follow this sheet; changing a choice needs the product owner's approval.

Status: **approved** by the product owner on 2026-12-06; updated 2026-12-09 (options apply at
once, D67; the bank's rounds and the disguise order stated exactly, as built). Built after
Minesweeper; in the app's game list since 2026-12-09 (#84).
Records our implementation choices only; the rules of Sudoku are not repeated here, but
everything a replay or a save depends on is.

**What players get, in one paragraph.** Every puzzle has exactly one solution and can be solved
by reasoning alone, with the techniques its level allows (§4). The game never checks numbers
against the solution, never gives hints and never fills in candidates: the player solves it,
and the board only shows what is on it (a number placed twice in a row, column or box is
marked, §7). Pencil marks (notes) are part of the game. Unlimited undo; a game can't be lost,
only won or abandoned.

---

## 1. Identity

| Field | Value |
|-------|-------|
| id | `sudoku` (never changes) |
| Display name | "Sudoku" (ARB key `sudokuTitle`, already there) |
| rulesVersion | 1 |

## 2. Options and stats keys

| Option | Values | Default |
|--------|--------|---------|
| Level | Easy / Medium / Hard (§4) | Easy **[C4]** |

- Options belong to a game, and a change of Level applies at once (D67), as Solitaire's Draw
  does: a game not being played (fresh, or over) is dealt again with it; a game being played
  asks first ("Start a new game with these settings?": it would count as lost), and Cancel keeps
  it, the change waiting for the next game.
- **Input** (Cell first / Number first, §7) is a chip on the screen, not an option: it changes
  what a tap means on screen, never what a move means, and is in neither the options JSON, the
  save nor the stats keys. Its last state is remembered as a screen preference (`prefs` in
  settings.json, D54).
- **Options JSON:** exactly `{"level": "easy"}`, `{"level": "medium"}` or `{"level": "hard"}`;
  anything else is a `FormatException`.
- Stats keys (fixed): `easy`, `medium`, `hard`. Played, won and best time per key.

## 3. State layout (`core`)

- **Cells** are numbered `row * 9 + column`, 0–80, row 0 at the top, column 0 on the left. Box
  `b` = `(row ~/ 3) * 3 + column ~/ 3`. A cell's **peers** are the 20 other cells in its row,
  column and box. This numbering is part of the save format and fixed forever.
- **State:**
  - `given`: which cells are givens, from the deal. Shared by every state of a game, never
    copied.
  - `cells`: `Uint8List(81)`, 0 = empty, 1–9 = the number in it (givens included).
  - `notes`: `Uint16List(81)`, bit `n − 1` set = pencil mark `n`. Only empty cells have notes.
- **Size:** about 250 bytes. `apply` copies `cells` (81 bytes) and, when the move touches
  notes, `notes` (162 bytes); everything else is shared.
- **Hash:** the engine's `Fnv32`, cell 0 → 80: `byte(cells[c] | (given ? 16 : 0))`, then
  `byte(notes[c] & 0xFF)`, then `byte(notes[c] >> 8)`.

## 4. Deal: a checked bank of puzzles, disguised per game

No puzzle is generated on the phone. The app ships a **bank** of puzzles that a script in `tool/`
made and graded offline, and the tests check every one of them. Each game takes a bank puzzle
and **disguises** it with a random symmetry, so the player sees a different-looking puzzle every
time with the same solving path and the same level.

### 4.1 What a level means

The levels are defined by the **techniques** a player needs, not by the number of givens (the
way HoDoKu, Simon Tatham's Solo and Sudoku Explainer grade: a puzzle is as hard as the hardest
step it needs). The techniques and their names are the well-known ones: Medium is exactly
HoDoKu's Medium ("Singles, Locked Candidates, Pairs, and Triples"), and Hard adds SudokuWiki's
"Tough" techniques, minus the ones that rely on the puzzle being unique. Each tier adds
techniques to the one below:

| Tier | Techniques added |
|------|------------------|
| **Easy** | Full house (the last empty cell of a row, column or box); naked single (a cell with one candidate left); hidden single (a number with one place left in a row, column or box) |
| **Medium** | Locked candidates (pointing and claiming); naked pair and triple; hidden pair and triple |
| **Hard** | Naked and hidden quad; X-Wing; Swordfish; Y-Wing (XY-Wing); XYZ-Wing; W-Wing; Simple Colouring (colour trap and colour wrap) |
| *Never shipped* | Anything else: Jellyfish, finned fish, chains and cycles, 3D Medusa, almost locked sets, uniqueness arguments (Unique Rectangle, BUG), forcing chains, trial and error |

Uniqueness arguments are left out on purpose: they are only valid because the puzzle has one
solution, many players don't count them as logic, and leaving them out keeps the grader fully
independent of the uniqueness check (§4.2).

A candidate is a number not yet placed among a cell's peers. The **grader** (`core`, pure)
solves a puzzle the way a player does: from the givens it keeps candidates, and repeatedly
applies the easiest technique of its allowed set that changes something, until the grid is full
or nothing applies. It never looks at a solution. A puzzle is:

- **Easy** when the grader limited to Easy solves it, and it has exactly **36 givens** **[C5]**;
- **Medium** when the grader limited to Medium solves it and the one limited to Easy doesn't;
- **Hard** when the grader limited to Hard solves it and the one limited to Medium doesn't;
- rejected otherwise.

### 4.2 The bank and the tool

- **`tool/sudoku_bank.dart`** makes the bank, offline, from a fixed seed, so running it again
  writes the same file. Round `r` draws everything from `Rng(r)`, in this order: a full random
  grid (backtracking), then an Easy dig of it, then a Medium/Hard dig of the same grid, the `Rng`
  going on from where the Easy dig left it. A dig removes givens one by one in a random order,
  keeping one only when removing it would break the rules below. For an **Easy** puzzle: the solution must stay unique and the Easy grader
  must still solve it, and digging stops at 36 givens. For **Medium/Hard**: the solution must
  stay unique, and digging goes on until no given can be removed (a minimal puzzle); then it is
  graded and kept if its level's list still has room. Puzzles that grade too easy or beyond Hard
  are thrown away. Each level takes the first puzzles that come in round order (rounds may run
  in parallel; the order is by `r`, never by which finished first) until it has **500**
  **[C6]**. Growing the bank
  later is a run of the tool with a bigger number; saves are not affected (§4.3).
- **Uniqueness** is checked by a separate **exact solver** (`core`, pure): bitmask
  backtracking, most-constrained cell first, stopping at the second solution. It shares no code
  with the grader, so the two check each other (§11).
- **`core/lib/games/sudoku/bank.dart`** holds the bank, written by the tool between marker lines
  (like Klondike's `winnable.dart`): per level one base64 string of puzzles one after another.
  A puzzle is an 81-bit mask of its givens (11 bytes, cell `c` at bit `c % 8` of byte
  `c ~/ 8`), then each given's number in cell order, 4 bits each (high half of a byte first),
  padded to a whole byte: 29 bytes for an Easy puzzle, about 24 for a Medium or Hard one. About
  **51 KB** in all; storing all 81 cells would take 81 KB. The grader and the exact solver are
  used by the tool and the tests only; the app never runs them, so they are not in the build.

### 4.3 From seed to puzzle

- **`deal(options, seed)`:** take puzzle `seed % 500` of the level's list (found by walking the
  list: microseconds), then disguise it with
  `Rng(seed)`, drawn in this order: a shuffle of the numbers 1–9 (relabelling); the order of the
  three bands; the order of the rows inside each band, one shuffle per band in the *new* band order
  (top band first, as arranged); the order of the three stacks; the order of the columns inside
  each stack, likewise in the new stack order (left stack first); then `nextInt(2)` = 1
  transposes (rows ↔ columns). These moves keep every row, column and box a row, column or box,
  so the solution stays unique and every technique step maps to the same step: the level is
  unchanged (§11 checks it). There are about 1.2 × 10¹² disguises per puzzle.
- **The deal is the disguised puzzle**: 81 numbers 0–9. `start(options, deal)` copies it into
  `cells` and marks the non-zero cells as `given`; `notes` start empty.
- **Saved as the puzzle itself**: a string of 81 characters `0`–`9`, row by row. `decodeDeal`
  accepts exactly that, and only when no two givens clash in a row, column or box; anything else
  is a `FormatException`. A new bank or a new disguise order therefore never changes an existing
  game.
- **No repeats.** The next game's seed is the previous game's seed + 1 (from the save, also a
  finished one), so all 500 puzzles of a level come once before any comes again, each time in a
  new disguise (one puzzle a day at one level: 16 months before a puzzle comes back). A change of level walks on from the same seed. The first game of an install, or
  the first after a broken save, starts at a random seed. The seed is never shown, and a puzzle
  can't be chosen or replayed (D50).

### 4.4 Why this way

| | Bank + disguise (chosen) | Generate on the phone | Seed table, as Klondike |
|---|---|---|---|
| What the player gets | exactly the puzzles the tests checked, disguised | puzzles no test ever saw | puzzles the tool checked, re-made on the phone |
| CPU per new game | microseconds | 10–100 ms in an isolate; Hard needs many tries | one generation, 10–100 ms |
| Size | about 51 KB | the generator only | about 8 KB + the generator |
| Freezes | the bank order | nothing | the generator code, forever |

The extra ~45 KB buys a deal that costs nothing at runtime and can't produce an unchecked
puzzle.

## 5. Moves and encoding

| Kind (bits 0–1) | Meaning |
|-----------------|---------|
| 0 `put(cell, n)` | Write number `n` in a cell |
| 1 `erase(cell)` | Empty a cell: its number and all its notes |
| 2 `noteOn(cell, n)` | Add pencil mark `n` |
| 3 `noteOff(cell, n)` | Remove pencil mark `n` |

- **One `int`:** bits 0–1 kind, bits 2–8 cell (0–80), bits 9–12 number (1–9; 0 for `erase`).
  Every valid code is below 2^13. Examples: put 5 in cell 0 = `2560`, erase cell 40 = `161`,
  note 3 on in cell 80 = `1858`.
- **The move states its result.** The app turns a tap into the move (a tap on a note that is
  set becomes `noteOff`), so no setting can change what a saved move means.
- **`decodeMove`** returns null for a code below 0 or from 2^13, a cell above 80, a `put` or
  note with number 0 or above 9, and an `erase` with a number.
- **Legality** (`isLegal`), on top of that:
  - Nothing is legal once the game is won.
  - `put`: the cell is not a given and doesn't already hold `n`. Writing over another number is
    legal. **A number that clashes with its peers is legal**: the game doesn't judge (§7).
  - `erase`: the cell is not a given and holds a number or at least one note.
  - `noteOn` / `noteOff`: the cell is empty, and the mark is off / on.
- **`put` tidies the notes**, as part of the move: the cell's own notes are cleared, and `n` is
  removed from the notes of its 20 peers. This uses only the board, never the solution, and
  Undo brings the notes back. There is no setting for it.
- **One undo group** = one move. This game has no auto-moves.

## 6. Events

| Event | Sound (docs/look.md §11, no new clips) |
|-------|-------|
| `placed(cell, n)` | place |
| `erased(cell)` | flip |
| `noted(cell, n, on)` | flip |
| `won` | win |

A new game plays `deal`. An illegal tap (writing on a given, a number that is already there,
a note on a filled cell) never reaches `Session.play`: the cell gives the small shake and the
"can't" sound, as in Solitaire.

## 7. Input

- **Number pad:** keys 1–9 and Erase. A key whose number is on the board nine times goes faint
  (it still works: the count is of what is on the board, right or wrong).
- **Pen | Pencil** chip on the screen: Pen writes numbers, Pencil toggles notes. Starts as Pen
  each time the screen opens. On screen it reads WRITE | NOTE (PEN | PENCIL read alike; PO,
  2026-12-09).
- **Cell first | Number first** chip on the screen, next to Pen | Pencil **[C3]**, so a player
  can switch in the middle of a game. Remembered between games (§2); Cell first the first time.
  Switching clears the selection. The words or drawings on both chips come with the look (#82).
  - **Cell first:** tap a cell to select it (tap it again to deselect), then a key: Pen writes
    the number, Pencil toggles the mark, Erase empties the cell. The cell stays selected, so
    several notes go in quickly. A key with no cell selected gives the small shake and the
    "can't" sound, which also tells a player who meant Number first which mode they are in.
  - **Number first:** tap a key to pick it (tap again to drop it); every tap on a cell then
    writes that number (Pen), toggles that mark (Pencil) or, with Erase picked, empties the
    cell. Tapping a filled cell (given or the player's) picks its number instead, unless Erase
    is picked.
  - **A number never replaces another** (PO, 2026-12-09): a slipped finger must not cost a
    filled cell. In Cell first a number key on a filled cell gives the shake; to change a
    number, Erase it first. The rules still allow the move (saves and replays are unchanged);
    the screen doesn't offer it.
- **Highlights** (screen state only, never saved): the selected cell; faintly its row, column
  and box; every cell holding the selected number (in Number first: the picked number), and
  that number in the notes. They show the player's own board and never the solution.
- **Clash marks [C1]:** a number that appears twice in a row, column or box is marked in both
  places (givens too), with a mark and not by colour alone (docs/look.md). This is the board
  showing its own rule, not a check against the solution: a wrong number that clashes with
  nothing stays unmarked. It also means a full board that is not won always shows why.
- **No** long-press, double-tap, drag, swipe or auto-filled candidates.
- Fixing a mis-tap is Undo (one tap).

## 8. Automation

None, apart from `put` tidying the notes (§5).

## 9. Lifecycle

- Starts counting at the first move (a note counts).
- **Won** when every cell holds a number and no row, column or box holds one twice. With a
  unique puzzle that is exactly the solution, so the state needs no solution.
- **Never lost [C2]:** no lives and no mistake counter. A stuck player starts a New game, which
  counts as abandoned (= played and lost, after the confirmation), as in Solitaire.
- **Undo:** unlimited, one move at a time. No undo after a win.

## 10. Screen and layout

The look of the board (lines, ink, tints, the clash mark, the win) goes into docs/look.md as its
own section before the UI is built; this is only what is where.

- Portrait, top to bottom: Home chip, the title with the level under it, the stats and settings
  chips (as Solitaire); the board, square, full width minus the margins; the number pad in two
  rows (1–5, then 6–9 and Erase), each key at least 44 pt; under it Pen | Pencil and Cell
  first | Number first in one row as wide as the pad; Undo and New game in the bottom corners,
  as in Solitaire (PO, 2026-12-09). Fits 360 × 640.
- Landscape: the board between the rails at full height; the pad (3 × 3 and Erase) in the
  right rail under the title; the two toggles in the left rail above Undo (the right rail is
  too short for both; approved by the PO 2026-12-09). Under about 354 pt between the insets,
  Home, Settings and Statistics lie in one row of icons, so the toggles keep their size
  (docs/look.md §8.1).
- The board is **one `CustomPainter`** with one gesture detector; a tap maps to a cell by
  arithmetic. It repaints only when the state, the selection or the theme changes. Numbers and
  notes are cached `TextPainter`s (the nine numbers, large and small, in a few inks).
- **No clock on screen**, as in Solitaire: the time shows on the win card and in the stats, so
  nothing ticks while the player thinks.
- **Win:** the win card (time and level), after the nine boxes lift and settle one after
  another (about 1 s, off with reduced motion; docs/look.md §13.3).
- Settings menu, game row: Level (Easy | Medium | Hard); then the app rows (Sound, Look).
- Board numbers and notes scale with the cell, not with the system text size (like card
  indices); every other text follows it.
- **Screen readers:** one node per cell through `semanticsBuilder` ("row 3, column 5: 7,
  given", "row 1, column 2: empty, notes 1, 4, 7", "… 3, clashes"), with a tap action. Pad keys
  and chips are buttons with labels.

## 11. Tests

- **Bank, every puzzle** (`core/test/games/sudoku/bank_test.dart`): each level's string decodes
  to exactly 500 puzzles with nothing left over; no givens clash; the exact solver finds
  exactly one solution; the grader solves it at its level and not at the level below; the
  grader's grid equals the exact solver's solution, and **no step of the grader ever removes the
  solution's number from a cell** (the test hands it the solution to watch every step); Easy
  ones have 36 givens; no puzzle is in the bank twice.
- **Disguise:** it maps rows, columns and boxes onto rows, columns and boxes; for every bank
  puzzle under one random disguise, the solution is still unique and the level unchanged.
- **Techniques:** each one on a published example position (HoDoKu's or SudokuWiki's guides),
  with exactly the eliminations the guide gives, and on a position where it doesn't apply.
- **Exact solver:** known puzzles with one, two and no solutions; an empty grid stops at two.
- **Deal vectors:** fixed seeds → frozen 81-character puzzles per level (freezes the bank order,
  the disguise and the `Rng` use).
- `decodeMove`: every code in [0, 2^13) is null or encodes back to itself.
- Legality table per move kind, including givens, clashes, notes on filled cells and anything
  after a win.
- `put` tidies exactly the peers' notes; undo brings them back.
- Win detection; a full board with a clash is not won.
- Hash: a frozen value for one start state. No-mutation test on `apply`. Replay test.
- Golden saves in `core/test/golden/sudoku/`: a mid-game with notes, a full board with a clash,
  a won game.
- The bank and disguise tests stay within ~1 minute.

## 12. Size

The bank is about 51 KB; logic and UI aim for ≤ 100 KB, so the game stays within
docs/ARCHITECTURE.md's ~150 KB. No images, no new sounds, no packages. The grader, the exact
solver and the generator are not in the build (§4.2).

## 13. Choices

| # | Choice | Status |
|---|--------|--------|
| C1 | Mark numbers that clash in a row, column or box? | **Decided (2026-12-06):** yes, always, no setting (§7). It uses only the board |
| C2 | Check numbers against the solution, with a number of wrong tries? | **Decided (2026-12-06):** no. No checking, no lives, no hints (D50) |
| C3 | How the player enters numbers | **Decided (2026-12-06):** a 1–9 pad and two chips on the screen: Pen \| Pencil and Cell first \| Number first (remembered; Cell first the first time) |
| C4 | Default level | **Decided (2026-12-06):** Easy |
| C5 | Givens in an Easy puzzle | **Decided (2026-12-06):** exactly 36 (may be tuned after playing; a new bank never breaks a save) |
| C6 | Puzzles per level in the bank | **Decided (2026-12-06):** 500 (about 51 KB for the three levels); 1000 would add about 51 KB |
| C7 | Levels | **Decided (2026-12-06):** three, defined by the well-known techniques of popular solvers (§4.1) |
| C8 | Pencil marks | **Decided (2026-12-06):** yes; `put` tidies the peers' marks; no auto-filled candidates |
| C9 | A clock on screen | **Decided (2026-12-06):** no, as Solitaire; time on the win card and in the stats |
