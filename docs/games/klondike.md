# Game sheet — Solitaire (`klondike`)

The choices this game makes within [docs/ARCHITECTURE.md](../ARCHITECTURE.md). Agents
implementing it follow this sheet; changing a choice needs the product owner's approval.

Status: **draft** (2026-11-28); the mechanics that saves lock (§2–§5) settled 2026-11-29. Part
of the first release (v1). Records our implementation choices only; the general rules of
Klondike are not repeated here, but everything a replay or a save depends on is.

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

- Options belong to a game, and a change of Draw applies at once (D67): a game not being played (fresh,
  or over) is dealt again with them; a game being played asks first ("Start a new game with these
  settings?": it would count as lost), and Cancel keeps it, the change waiting for the next game.
- **Deck** (left / right, docs/look.md §8.6) is a screen preference, not an option: it only
  moves the stock, waste and foundations on screen, applies at once, and is in neither the
  options JSON, the save nor the stats keys.
- **Options JSON:** exactly `{"draw": 1}` or `{"draw": 3}`; anything else is a
  `FormatException`. An option added later treats its missing key as today's behaviour, so old
  saves keep loading.
- Stats keys (fixed): `draw1`, `draw3`.

## 3. State layout (`core`)

- **Card** = `int` 0–51: `suit * 13 + rank`. Rank 0 = ace … 12 = king. Suit order ♣ ♦ ♥ ♠ is fixed
  forever, because it is part of the save format. ♣ and ♠ are black, ♦ and ♥ red.
- **13 piles** in a fixed order: 0 = stock, 1 = waste, 2–5 = foundations, 6–12 = columns from
  left to right (pile 6 gets 1 card in the deal, pile 12 gets 7). Each pile is an unmodifiable
  `List<int>`, bottom → top; the stock's top (its last element) is drawn first. The Deck
  setting (§2) moves screen positions only, never pile numbers.
- **Foundations are fixed by suit [C8]:** pile 2 + suit, so 2 = ♣, 3 = ♦, 4 = ♥, 5 = ♠. Every
  card has exactly one foundation it can go to.
- **Face-down cards** only exist in the stock and at the bottom of columns. So the state stores one
  `down` count per column instead of a flag per card. Waste and foundation cards are face up.
- Also stored:
  - `draw`: 1 or 3, copied from the options by `start`.
  - `recycles`: how often the waste was turned back into the stock; starts at 0 (ready for C3).
  - `fan`: how many cards of the last draw are still on the waste, 0–3. Display only: the
    draw-3 waste shows that many cards fanned (at least the top one) **[C10]**.
  - `moves`: every move played, including the cards auto-complete sends up (§8); each `move`,
    `draw` and `recycle` counts 1 **[C11]**. Shown in the status line. Because it lives in the
    state, Undo rolls it back **[C13]**.
- **Size:** a few hundred bytes in memory.
- **Reuse:** a move touches at most two piles (plus the counters); `apply` keeps the other lists
  as they are.
- **Hash:** the engine's `Fnv32`, in exactly this order: for each pile 0 → 12, `byte(length)`
  followed by `byte(card)` for each card bottom → top; then `byte(down)` for piles 6 → 12; then
  `byte(draw)`; then `uint32(recycles)`. `fan` and `moves` are not hashed: they don't affect
  legality. `recycles` doesn't either while passes are unlimited; it is hashed so that a pass
  limit (C3) later doesn't change the hash of existing games.

## 4. Deal

- **`deal(options, seed)`:** `cards = [0, 1, …, 51]`, then `Rng(seed).shuffle(cards)` (the
  engine's frozen shuffle, docs/ARCHITECTURE.md §5). The options don't change the deal: the same seed
  gives the same cards for draw-1 and draw-3.
- **`start(options, deal)`** lays out the permutation `d` in this order:
  - column `c` = 0–6 (pile 6 + `c`) gets `d[c(c+1)/2]` … `d[c(c+1)/2 + c]`, bottom → top, with
    `down = c`. So pile 6 gets `d[0]`, pile 7 gets `d[1..2]`, …, pile 12 gets `d[21..27]`; only
    each column's top card is face up;
  - the stock gets `d[28..51]` in that order, so `d[51]` is drawn first;
  - waste and foundations start empty; `recycles`, `fan` and `moves` start at 0.

  (A real table deals row by row; with a uniformly shuffled deck that is equally random, and
  plain slices are easier to test.)
- **Saved as the 52 numbers**, not the seed. `decodeDeal` accepts exactly 52 ints that form a
  permutation of 0–51; anything else is a `FormatException`.
- The seed is not shown, and a deal can't be chosen or played again (decided 2026-12-03): the
  save keeps the seed only to pick the next deal from.
- **Only winnable deals [C6].** A new game's seed comes from a table of checked seeds in
  `core/lib/games/klondike/winnable.dart`, one bit per seed: seeds 0–32767 are checked for
  draw-1, 32768–65535 for draw-3. `tool/winnable_deals.dart` makes it: a search with every card
  known finds a won game, and the seed is marked only if that game replays to won through
  `KlondikeRules`. A deal the search gives up on counts as not winnable. Winnable means winnable
  with perfect play; the player still can't see the face-down cards.
- **No repeats.** The next game takes the first winnable seed after the previous game's seed
  (from the save, also a finished one), in the part of the table for its draw count, wrapping
  round. So every winnable deal comes once before any comes again. Both parts share that place:
  after a change of draw count the walk goes on from the same offset (seed modulo 32768), so
  neither part goes back over deals it already dealt. The first game of an install, or the first
  after a broken save, starts at a random place. The table only picks seeds: `deal(options, seed)` is unchanged, and
  saves still hold the deal itself, so a new table never changes an existing game.

## 5. Moves and encoding

| Kind (bits 0–1) | Code | Meaning |
|-----------------|------|---------|
| 0 `move(from, to, count)` | `from << 2 \| to << 6 \| count << 10` | Move the top `count` cards of pile `from` onto pile `to` |
| 1 `draw` | exactly `1` | Stock → waste: `min(draw, stock length)` cards |
| 2 `recycle` | exactly `2` | Waste back to the stock |
| 3 | — | never a valid move |

- **One `int`:** bits 0–1 kind, bits 2–5 from (valid: 1–12), bits 6–9 to (valid: 2–12),
  bits 10–13 count (valid: 1–13). Every valid code is in [0, 2^14). Examples: draw = `1`, recycle = `2`, waste → pile 8 =
  `1540`, pile 6 → ♣ foundation = `1176`, three cards from pile 9 to pile 7 = `3556`.
- **One code per move.** `decodeMove` returns null for: a code below 0 or from 2^14; kind 3;
  `draw` or `recycle` with any other bit set; a `move` with `from` or `to` above 12, `count` 0 or
  above 13, `from == to`, `from` = stock, `to` = stock or waste, foundation → foundation, or
  `count` above 1 from the waste, from a foundation or onto a foundation. Those can never be
  legal.
- **Legality** (`isLegal`), on top of that:
  - Nothing is legal once the game is won: all four foundations hold 13 cards. `outcome` is
    `won` then and `playing` otherwise; it never returns `lost` in v1 (§9).
  - `draw`: the stock is not empty. Cards go one at a time from the stock's top onto the waste,
    so the last card taken ends on top. `fan` becomes the number of cards drawn.
  - `recycle`: the stock is empty and the waste is not. The waste, reversed, becomes the stock,
    so the cards come out in the same order again. `recycles` + 1, `fan` = 0.
  - `move` onto a foundation: one card, of that foundation's suit, whose rank equals the
    foundation's length (an ace on an empty one, then 2, 3, …).
  - `move` onto a column: the moved cards are face up (in a column: `count` ≤ its face-up
    cards). Onto an empty column the bottom moved card is a king; otherwise it is one rank lower
    than the column's top card and of the other colour.
  - A foundation's top card may move back onto a column, by tap and by drag **[C9]**.
- **Turning over** a face-down card is **not** a separate move **[C4]**. When a move leaves a
  column with only face-down cards (length = `down` > 0), its top card turns face up as part of that
  move (`down` − 1), and shows up as a `flipped` event.
- After every move of any kind (`move`, `draw`, `recycle`) `moves` + 1; a `move` from the waste also sets `fan` to `max(0, fan − 1)`.
- **One undo group** = the player's move, plus the auto-complete it sets off (§8).

## 6. Events

| Event | Sound |
|-------|-------|
| `moved(card, from, to, count)` | place |
| `flipped(card)` | flip |
| `drew(count)` | flip |
| `recycled` | deal |
| `toFoundation(card)` | place |
| `won` | win jingle |

Illegal moves never reach `Session.play`: the app checks them with `isLegal` itself and plays
the soft "can't" sound.

## 7. Input

- **Tap a face-up card in the waste or a column:** move it (with the cards on top of it) to the best legal place: its
  foundation (top card only) → the first non-empty column it fits, in pile order 6 → 12 → the
  leftmost empty column. A king that already lies at the bottom of a column moves to the next
  empty column to its right, wrapping (PO 2026-12-02: some players like a tidy table more than
  a low move count). Nothing legal: a small shake and the "can't" sound.
- **Tap a foundation's top card:** move it back down to the first column it fits, same order
  **[C9]**.
- **Draw-3 waste:** only the top card responds; the fanned cards under it don't.
- **Tap the stock:** draw, or recycle when the stock is empty.
- **Drag a face-up card** (with everything on top of it): drop on a pile. An illegal drop slides
  back.
- **Face-down cards:** no input; they turn over by themselves.
- **No double-tap** (docs/ARCHITECTURE.md §8).

## 8. Automation

- **No auto-move [C5]:** a tap plays only the tapped move. Cards never go to the foundations by
  themselves during play, and there is no setting for it.
- **Auto-complete:** when the player's move leaves the stock and the waste empty and every card
  face up, the rest of the game plays out by itself in the same undo group, one card at a time,
  and ends in the win. There is no button.
- **Auto-complete order:** repeatedly the lowest-ranked column top that fits its foundation;
  ties go by pile order.

Auto-complete is saved as real moves (docs/ARCHITECTURE.md §7). It is computed by pure functions in
`core/lib/games/klondike/` (`canAutoComplete`, `autoComplete`; a tap's move by `bestTarget`); the
app appends it to the player's move and passes the whole group to `Session.play`. Never on undo
or load, and never before the first move (docs/ARCHITECTURE.md §6). Older saves may hold
auto-moves; they are ordinary legal moves and still replay.

## 9. Lifecycle

- Starts counting at the first move (a draw counts).
- **No automatic "lost" in v1.** Reliably detecting "no moves left" is hard with stock cycling.
  The player ends a stuck game with New game or Give up, which counts as abandoned = loss.
- **Undo:** unlimited, one group at a time. No undo after a win.

## 10. Screen and layout

- Top row: stock, waste, four foundations (♣ ♦ ♥ ♠, an empty one shows a faint suit mark).
  Below: seven columns.
- Portrait: card width = screen width ÷ 7, minus gaps. Landscape: card size from the height.
- Column overlap: face-down cards overlap more tightly than face-up ones; long columns squeeze to
  fit the screen.
- Draw-3 waste: shows `max(1, fan)` cards fanned while the waste isn't empty (Windows style)
  **[C10]**; draw-1 shows the top card.
- Buttons, sitting on the table (`docs/look.md` §8): Home (top left), a settings button (top
  right), Undo (bottom left), Deal again = new game (bottom right). No Redo, no Restart
  **[C12]**. Settings opens a menu of toggles: Draw 1 / 3, Deck left / right, Sound on / off,
  Look day / night.
  Status: the move count under the title.
- Win: our own short celebration (docs/ARCHITECTURE.md §9).
- Screen readers: every card widget has a label ("seven of hearts", "face-down card") and a tap
  action.
- Deck: Left | Right (§2) puts the stock on the player's side; a fully mirrored table is not
  planned.

## 11. Tests

- Deal: seed → permutation test vectors; pile sizes and `down` counts after `start`.
- `decodeMove`: every code in [0, 2^14) is null or encodes back to itself; negative codes and
  codes from 2^14 are null.
- Legality table for each move kind, including edge cases (empty columns, recycling an empty
  waste, foundation → column, anything after a win).
- Hash: a frozen value for the start state of one deal, so the byte order can't drift.
- No-mutation test on `apply`.
- Auto-complete on a scripted near-won deal ends in `won`.
- Golden saves in `core/test/golden/klondike/`: a draw-1 mid-game, a draw-3 game with recycles,
  a near-won game (one move left) and a won game. The app drops a finished save on load
  without touching stats (docs/ARCHITECTURE.md §6).
- A debug-only "nearly won" test deal, used for the first win check.

## 12. Size

Soft target: ≤ 150 KB for logic + UI. Sounds count separately (docs/ARCHITECTURE.md §9).

## 13. Choices

Decided ones were approved by the product owner on 2026-11-29.

| # | Choice | Status |
|---|--------|--------|
| C1 | Default draw mode | **Decided:** 1 card |
| C2 | Scoring (standard or Vegas): v1, later, or never? | **Decided (2026-12-03):** never; the stats are the score |
| C3 | Limit on passes through the stock? | Open; unlimited |
| C4 | Cards turn over automatically, or by tapping them? | **Decided:** automatically, as part of the move |
| C5 | Auto-move to the foundations | **Decided (2026-12-02):** no auto-move, and no setting for it |
| C6 | Winnable-only deals | **Decided (2026-12-03):** always, from a table of checked seeds with no repeats (§4); no setting |
| C7 | Hints in v1? | **Decided (2026-12-03):** never |
| C8 | Foundations fixed by suit, or any ace on any empty one? | **Decided:** fixed by suit |
| C9 | Cards back from a foundation onto a column? | **Decided:** yes, the top card, by tap and drag |
| C10 | Draw-3 waste fan | **Decided:** Windows style, what is left of the last draw |
| C11 | What "moves" counts | **Decided:** every move counts, including the cards auto-complete sends to the foundations |
| C12 | Redo and Restart buttons | **Decided (2026-12-01):** neither; Undo and Deal again only |
| C13 | Does Undo roll back the move count? | **Decided:** yes (it lives in the state) |
