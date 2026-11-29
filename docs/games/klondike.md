# Game sheet — Solitaire (`klondike`)

The choices this game makes within [ARCHITECTURE.md](../../ARCHITECTURE.md). Agents
implementing it follow this sheet; changing a choice needs the product owner's approval.

Status: **draft** (2026-11-28). Part of the first release (v1).
Records our implementation choices only; the rules of Klondike are not repeated here.

> **Why two names?** "Solitaire" (US) or "Patience" (UK) is the family name for all one-player
> card games. Klondike is the specific one that Windows simply called "Solitaire". The app shows
> **Solitaire**, because that's what people know and search for. Internally it is **`klondike`**,
> because FreeCell and Spider are solitaire games too and will get their own ids.

---

## 1. Identity

| Field | Value |
|-------|-------|
| id | `klondike` (never changes) |
| Display name | "Solitaire" (ARB key `klondikeTitle`) |
| rulesVersion | 1 |

## 2. Options and stats keys

| Option | Values | Default |
|--------|--------|---------|
| Draw | 1 card / 3 cards | 1 card **[C1]** |
| Scoring | none in v1 | **[C2]** |
| Passes through the stock | unlimited in v1 | **[C3]** |

- Options belong to a game: changing Draw takes effect from the next game.
- Stats keys (fixed): `draw1`, `draw3`.

## 3. State layout (`core`)

- **Card** = `int` 0–51: `suit * 13 + rank`. Rank 0 = ace … 12 = king. Suit order ♣ ♦ ♥ ♠ is fixed
  forever, because it is part of the save format.
- **13 piles** in a fixed order: 0 = stock, 1 = waste, 2–5 = foundations, 6–12 = columns. Each pile
  is an unmodifiable `List<int>`, bottom → top.
- **Face-down cards** only exist in the stock and at the bottom of columns. So the state stores one
  `down` count per column instead of a flag per card.
- Also stored: options, number of stock passes (ready for C3), move count.
- **Size:** under 200 bytes in memory.
- **Reuse:** a move touches at most two piles; `apply` keeps the other eleven lists as they are.
- **Hash:** FNV-1a (engine's `Fnv32`) over every field that affects legality: pile lengths, cards,
  down counts, the draw count and the stock pass count.

## 4. Deal

- The random step produces a **permutation of the 52 cards** from `Rng(seed)`, using the frozen
  shuffle from the engine (ARCHITECTURE.md §5).
- `start(deal)` lays out the columns and the stock from that permutation in a fixed order,
  documented in the code.
- **Saved as the 52 numbers**, not the seed. `dealNo` is the 32-bit seed: shown as "Deal #…" and
  used for "play this deal again".
- Deals are not checked for winnability in v1 **[C6]**.

## 5. Moves and encoding

| Kind | Meaning |
|------|---------|
| `move(from, to, count)` | Move `count` cards from one pile to another |
| `draw` | Stock → waste (1 or 3 cards, per the option) |
| `recycle` | Waste back to the stock |

- Turning a face-down card over is **not** a separate move. It happens automatically as part of
  the move that uncovers it **[C4]**, and shows up as a `flipped` event.
- **One `int`:** bits 0–1 kind, bits 2–5 from (0–12), bits 6–9 to (0–12), bits 10–13 count (1–13).
- **One undo group** = the player's move plus the auto-moves it triggered.

## 6. Events

| Event | Sound |
|-------|-------|
| `moved(card, from, to, count)` | place |
| `flipped(card)` | flip |
| `drew(count)` | flip |
| `recycled` | deal |
| `toFoundation(card)` | place |
| `won` | win jingle |

Illegal moves never reach `core`. The app rejects them itself and plays the soft "can't" sound.

## 7. Input

- **Tap a face-up card:** move it (with the cards on top of it) to the best legal place. Proposed
  order: foundation → a column with face-up cards → an empty column. Nothing legal: a small shake
  and the "can't" sound.
- **Tap the stock:** draw, or recycle when the stock is empty.
- **Drag a face-up card** (with everything on top of it): drop on a pile. An illegal drop slides
  back.
- **Face-down cards:** no input; they turn over by themselves.
- **No double-tap** (ARCHITECTURE.md §8).

## 8. Automation

| Feature | Behaviour | Default |
|---------|-----------|---------|
| Auto-move to foundation | off / safe only / always. "Safe" = only cards that can never be needed in the columns again. | safe only **[C5]** |
| Auto-complete | A button appears once the stock and waste are empty and every card is face up. It plays out the rest as one undo group, animated. | on |

All auto-moves are saved as real moves (ARCHITECTURE.md §7). They are computed by pure functions in
`core/lib/games/klondike/` (`autoMoves`, `autoComplete`, `bestTarget`); the app appends them to
the player's move and passes the whole group to `Session.play`. Never on undo, redo, restart or
load, and never before the first move (ARCHITECTURE.md §6).

## 9. Lifecycle

- Starts counting at the first move (a draw counts).
- **No automatic "lost" in v1.** Reliably detecting "no moves left" is hard with stock cycling.
  The player ends a stuck game with New game or Give up, which counts as abandoned = loss.
- **Undo:** unlimited, one group at a time, including auto-moves. No undo after a win.

## 10. Screen and layout

- Top row: stock, waste, four foundations. Below: seven columns.
- Portrait: card width = screen width ÷ 7, minus gaps. Landscape: card size from the height.
- Column overlap: face-down cards overlap more tightly than face-up ones; long columns squeeze to
  fit the screen.
- Toolbar: New, Undo, Restart, Options. Menu: Copy game code, Stats, Settings. Status: time and
  moves.
- Win: our own short celebration (ARCHITECTURE.md §9).
- Screen readers: every card widget has a label ("seven of hearts", "face-down card") and a tap
  action.
- Later: a left-handed (mirrored) layout.

## 11. Tests

- Deal: seed → permutation test vectors; pile sizes after `start`.
- Legality table for each move kind, including edge cases (empty columns, recycling an empty
  waste).
- No-mutation test on `apply`.
- Auto-complete on a scripted near-won deal ends in `won`.
- Golden saves: a draw-1 mid-game, a draw-3 game with recycles, a won game.
- A debug-only "nearly won" test deal, used for the first win check.

## 12. Size

Soft target: ≤ 150 KB for logic + UI. Sounds count separately (ARCHITECTURE.md §9).

## 13. Open choices

| # | Choice | Default until decided |
|---|--------|-----------------------|
| C1 | Default draw mode: 1 or 3 cards? | 1 card |
| C2 | Scoring (standard or Vegas): v1, later, or never? | Not in v1 |
| C3 | Limit on passes through the stock? | Unlimited |
| C4 | Cards turn over automatically, or by tapping them? | Automatically |
| C5 | Default auto-move setting | Safe only |
| C6 | Winnable-only deals | Later, as a shipped list of checked seeds (4 bytes each) |
| C7 | Hints in v1? | No |
