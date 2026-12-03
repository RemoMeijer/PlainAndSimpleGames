# Game sheet — Minesweeper (`mines`)

The choices this game makes within [docs/ARCHITECTURE.md](../ARCHITECTURE.md). Agents
implementing it follow this sheet; changing a choice needs the product owner's approval.

Status: **draft** (2026-11-28). Not in v1 (decided): the first game after v1, and the first grid
game (it introduces the grid kit and the one-painter board).
Records our implementation choices only; the rules of Minesweeper are not repeated here.

---

## 1. Identity

| Field | Value |
|-------|-------|
| id | `mines` (never changes) |
| Display name | "Minesweeper" (ARB key `minesTitle`) **[C1]** |
| rulesVersion | 1 |

## 2. Options and stats keys

| Option | Values | Default |
|--------|--------|---------|
| Difficulty | Beginner / Intermediate / Expert (the classic sizes) / Custom | Beginner |
| Custom size | up to 32 × 32 cells | **[C2]** |
| Question marks | on / off | off **[C3]** |
| First tap | always a safe cell / always opens an area | opens an area **[C4]** |

- Stats keys (fixed): `beginner`, `intermediate`, `expert`, `custom`. All custom sizes share one
  key and get no best time, so stats can't grow without limit.

## 3. State layout (`core`)

- **Board** = one `Uint8List(width × height)`, one byte per cell:

  | Bits | Meaning |
  |------|---------|
  | 0–3 | number of neighbouring mines (0–8) |
  | 4 | mine |
  | 5 | revealed |
  | 6 | flag |
  | 7 | question mark |

- Also stored: width, height, mine count, and cached counters (cells revealed, flags placed) so
  "won?" and "mines left" are instant. If lost: which cell exploded.
- **Size:** the Expert board is 480 bytes.
- **Immutability:** `apply` copies the byte list once per move (cheap at this size) and changes
  only the copy.
- **Flood fill:** an explicit queue on that copy, no recursion.
- **Hash:** FNV-1a over size + cell bytes.

## 4. Deal — made by the first tap

- Because the first tap must be safe, the mines can't be placed before the player taps. For this
  game the deal is made **by the first reveal**: the mines are placed by `Rng(seed)`, avoiding the
  tapped cell (and its neighbours, with C4).
- **This needs one addition to the game contract** (docs/ARCHITECTURE.md §4), written together with this game,
  not before: `dealsOnFirstMove`, `deal(options, seed, firstMove)` and `start(options, deal?)`.
  Until the first reveal the board has no mines. The first move then replaces that mine-less
  start state, so undo never returns to it.
- **"Same board again" reuses the stored deal**, not the seed: the same seed with a different
  first tap gives a different board.
- **Saved as the mine positions** (an Expert-sized bitmap is 60 bytes, base64 in the JSON), not
  as the seed. Changing the placement code later never breaks saves.
- Boards that never require guessing: later **[C6]**. They need a solver, run in an isolate.

## 5. Moves and encoding

| Kind | Meaning |
|------|---------|
| `reveal(cell)` | Open a cell |
| `mark(cell, to)` | Set the cell's mark: `to` = flag / question / none. The **app** works out the cycle (flag → question mark if on → nothing); the move states the result, so changing the question-mark setting can never change what a saved move means (docs/ARCHITECTURE.md §4, v0.7). |
| `chord(cell)` | Open the neighbours of a number whose flags are all placed |

- **One `int`:** bits 0–1 kind, bits 2–11 cell index (up to 1024 cells, so a custom board can be
  at most 32 × 32), bits 12–13 the mark for `mark` (0 none, 1 flag, 2 question).
- **One undo group** = one move. This game has no auto-moves.

## 6. Events

| Event | Sound | Screen reader |
|-------|-------|---------------|
| `revealed(count)` | click (1 cell) / short cascade (an area opened) | "12 cells opened" |
| `marked(cell, flag / question / none)` | tick | "Flag placed, 9 mines left" |
| `exploded(cell)` | retro boom | "Mine. Game over" |
| `won` | win jingle | "You won" |

## 7. Input

- **Tap** = reveal. **Long-press** = flag (with a short vibration). **Tap on a number** = chord.
- A **flag-mode toggle** in the toolbar swaps tap and long-press, for players who don't like
  long-pressing.
- Before the first reveal, only reveal works (there is no deal yet).
- **No double-tap** (docs/ARCHITECTURE.md §8).
- The board is **one `CustomPainter`** with one gesture detector; a tap position maps to a cell
  by arithmetic.

## 8. Automation

None, apart from the flood fill, which is part of the reveal itself.

## 9. Lifecycle

- Starts counting at the first reveal.
- **Lost** when a mine is revealed: all mines and wrong flags are shown, no further moves.
- **Won** when every safe cell is revealed. The remaining mines are then shown as flagged.
- **Undo:** none by default **[C5]**, as in the classic game. The toolbar hides Undo for this game.
- After a loss, "Same board again" starts a **new** game with the same deal (it counts as played).

## 10. Screen and layout

- Status bar: mines left, new-game button (our own retro design, not a copy of the classic
  smiley), time.
- **Minimum cell size ~32–40 dp.** In portrait, the wide Expert board is shown rotated (tall
  instead of wide). That's only a mapping in the layout; `core` doesn't change. If it still
  doesn't fit: pinch-zoom and pan.
- Cells use the shared bevel painter: raised = closed, flat = open. Digits are cached
  `TextPainter`s, colours come from `RetroTheme`.
- Screen readers: `semanticsBuilder` gives one node per cell, with its state and a tap action.

## 11. Tests

- Deal: exact mine count; the first cell (and its neighbours with C4) never gets a mine; same
  seed + same first tap = same board.
- Flood fill on known boards; an Expert board with no mines opens fully without problems.
- Chord with correct and with wrong flags.
- Win and loss detection.
- No-mutation test on `apply`.
- Golden saves: a mid-game, a won game, a lost game.

## 12. Size

Soft target: ≤ 150 KB for logic + UI.

## 13. Open choices

| # | Choice | Default until decided |
|---|--------|-----------------------|
| C1 | Display name "Minesweeper" or "Mines"? | Minesweeper |
| C2 | Custom sizes in the first Minesweeper release, or later? | Later |
| C3 | Question marks option | Off, can be turned on in settings |
| C4 | First tap: safe cell only, or always opens an area? | Always opens an area |
| C5 | Undo: none, flags only, or everything? | None |
| C6 | Boards that never need guessing | Later |