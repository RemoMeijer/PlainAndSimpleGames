# Look sheet: "Lamp & Lid"

How Plain & Simple Games looks, moves and sounds. This is the spec for every screen, painter,
animation and sound in the app, in the same way that `docs/games/<id>.md` is the spec for a
game's rules. It was chosen by the maintainer after several rounds of playable mockups
(December 2026). The numbers below come from the approved mockup; the pictures in
[`docs/look/`](look/) are screenshots of it.

Read the whole sheet before you paint anything. If something here is unclear, contradicts
`docs/ARCHITECTURE.md` or a game sheet, or you need a value that isn't here: ask, don't invent. The
game sheets win on rules (piles, moves, input); this sheet wins on how things look.

**Contents:** 1 Idea · 2 Rules of the system · 3 Colour · 4 Material: edges, light, texture ·
5 Type · 6 Cards · 7 Home screen · 8 Solitaire screen · 9 Win · 10 Motion · 11 Sound · 12 Night
edition · 13 Per-game colour and Minesweeper · 14 Accessibility · 15 Building it in Flutter ·
16 What we rejected, and why · 17 Decisions and open points

---

## 1. The idea

> A small, well-made board-game box under one desk lamp. Every screen is printed card lying on
> a printed board; every object shows its thickness, catches the same light, and moves like card
> in a hand.

People open this app to kill a few minutes and to get away from the noise on their phone. It
should feel like a **well-made toy**: calm, soft and tactile, with plenty of small feedback, all
of one piece. Think of a pastel playing-card set: blush pink and deep teal on warm white, big
simple circles, small line drawings, spaced small caps, rounded corners, visible card thickness,
one soft light.

The pastels are for the table, the backs, the covers and the chrome. **The card corners are
never pastel**: rank and suit are strong ink and must read at a glance on a phone.

| Home | Solitaire | Win |
|---|---|---|
| ![Home screen, light](look/home-light.webp) | ![Solitaire board, light](look/board-playing-light.webp) | ![Win card over the cascade, light](look/win-light.webp) |

| Minesweeper's cover (once it ships, without the sticker) | Home, night edition | Solitaire, night edition |
|---|---|---|
| ![Minesweeper cover](look/home-minesweeper-light.webp) | ![Home screen, night](look/home-night.webp) | ![Solitaire board, night](look/board-night.webp) |

The screenshots are 3/4-size captures of a 390 × 844 pt phone frame. Where a picture and the
numbers in this sheet disagree, the numbers win.

## 2. The rules of the system

One fixed system, every screen. A game brings its own **colours** (§13), never its own shapes,
motion, type or sound. These are the rules to check every new widget against:

1. **Everything is printed card.** Surfaces are flat printed colour with a fine paper grain
   (§4.3). No gradients on objects, no glass, no gloss, no felt, no wood, no photos.
2. **Everything that lies on the table shows its edge**: a solid strip of a darker tone of its
   own colour directly below it (§4.1). That strip is the card's thickness.
3. **Hollows are pressed in, not drawn round.** Empty places (slots) are shallow recesses in the
   board, with an inner shadow and no edge strip.
4. **One light.** A soft lamp above and slightly to the top left. Every shadow falls down and a
   little to the right, short and soft. Nothing has its own lighting or glow, except the faint
   night glow in §12.
5. **Round, never sharp.** Three radii only (§2.1).
6. **Big circles, small line drawings.** Decoration is one big flat circle with a small line
   drawing in it (covers, card centres, the win card), and two huge, very faint printed circles
   in the background of the home screen and the table.
7. **Spaced small caps** for every label. Sentence case is used only for the one headline on the
   win card ("Well played").
8. **Only one thing is loud at a time.** Per screen there is one accent-coloured element (the
   Play button on home, the Deal again button on the win card). Everything else is quiet. This is
   the main lesson from the cheap-looking Solitaire apps: there, everything is equally loud.
9. **Things move like card**: lift, slide, settle (§10). Nothing moves while the player isn't
   doing anything. No idle animation, no pulsing, no ticking.
10. **Sounds are paper and card** (§11). No beeps, no music.

### 2.1 Shape tokens

| Token | Value | Used for |
|---|---|---|
| `radiusCard` | 6 pt at a 48 pt card, i.e. **12.5 % of card width** | cards, slots, the card-shaped tiles of other games |
| `radiusChip` | 12 pt | chips (round buttons), the Play button uses `radiusChip + 4` = 16 pt |
| `radiusLid` | 18 pt | game covers; the win card uses `radiusLid + 2` = 20 pt |
| Edge strip | card 2 pt · chip 3 pt · Play button 5 pt · win card 5 pt · cover 6 pt | §4.1 |
| Spacing base | 4 pt | gutters 10–18 pt, see each screen |
| Touch target | 44 × 44 pt minimum | every chip; cards are tapped as a whole |

## 3. Colour

### 3.1 The shared palette

One palette for the whole app. Every game picks its colours from it (§13); nothing outside it
is used. Values for light and for the night edition (§12):

| Name | Light | Night | Role |
|---|---|---|---|
| Warm paper (home) | `#F5EDE5` | `#12151C` | home background, never pure white or black |
| Blush sand | `#EEDDD3` | `#181F28` | Solitaire table |
| Card paper | `#FFFCF6` | `#EAE3D6` | card faces, chips (light), win card |
| Card paper edge | `#DCCCBE` | `#8B8174` | the edge strip under card faces and the win card |
| Card ink | `#23252A` | `#1E2025` | black suits, rank text, win headline |
| Card red | `#BC3240` | `#AE2D3A` | red suits only |
| Deep teal | `#2D6A66` (edge `#1C4643`) | accent `#7CC8BD` (edge `#3B8379`) | accent, Solitaire cover, card backs |
| Blush | `#F2C2BB` | `#F3B6AE` | circles on covers and backs, the win circle |
| Teal mist (black-suit disc) | `#D5E8E2` | `#C9E0DA` | the disc behind black pips |
| Rose mist (red-suit disc) | `#F9DCD6` | `#F2CDC6` | the disc behind red pips |
| Sky | `#CADDF0` (edge `#97B3CF`) | `#22324A` (edge `#0F1826`) | Minesweeper cover |
| Stone | `#E4DDD3` | `#2A2724` | Minesweeper table (D66: no sky inside the game) |
| Butter | `#F5E4B0` | `#EAD79C` | Minesweeper circle |
| Sage | `#CDDFBD` (edge `#A3BC8F`) | `#2B4130` (edge `#14221A`) | Sudoku cover (D64) |
| Pale sage | `#E3EADB` | `#1A221C` | Sudoku table (D74) |
| Lilac (reserve) | `#DDD1EE` | about 10 % lighter | later games |

### 3.2 Every token, light and night

This is the full token table of the approved look. Implement it as one table in `lib/retro/`
(§15.1). Names are given in the mockup's kebab case; use lowerCamelCase in Dart
(`table-print2` → `tablePrint2`).

**App chrome (shared by all games)**

| Token | Light | Night | What it colours |
|---|---|---|---|
| `bg` | `#F5EDE5` | `#12151C` | home screen background |
| `bg-print` | `#EDE0D5` | `#181D27` | the two big faint circles on the home screen |
| `chrome` | `#4A3C39` | `#EBDDD4` | wordmark, labels on home |
| `chrome-soft` | `#705E58` ¹ | `#7F8B98` | secondary labels, footer, disabled Play label |
| `chip` | `#FFFCF6` | `#222A35` | chip face |
| `chip-edge` | `#D8C5B8` | `#0B0E13` | chip edge strip |
| `chip-ink` | `#4A3C39` | `#EBDDD4` | chip label and icon |
| `accent` | `#2D6A66` | `#7CC8BD` | Play button, Deal again on the win card, current page dot (night) |
| `accent-edge` | `#1C4643` | `#3B8379` | edge strip of accent buttons |
| `on-accent` | `#FFFCF6` | `#0F2421` | label on accent buttons |
| `dot` | `#CDB8AD` | `#2E3846` | page dots; the outline of the disabled Play button |
| `dot-on` | `#4A3C39` | `#EBDDD4` | the current page dot |
| `shadow` | `rgba(112,72,56,.16)` | `rgba(0,0,0,.42)` | every soft shadow (tinted warm in light, never grey) |
| `glow` | transparent | `rgba(243,182,174,.18)` | night-only halo on the Solitaire cover, the Play button and the wordmark dot |
| `mark` | = `sol-circle` | = `sol-circle` | the small dot above the wordmark |

¹ The mockup used `#93807A`, which is only 2.8–3.2 : 1 on the table and the home background.
`#705E58` is the same hue darkened to 4.6–5.3 : 1 (§14). Use `#705E58` for both `chrome-soft`
and `hud-soft` in light.

**Cards (shared by all card games)**

| Token | Light | Night |
|---|---|---|
| `paper` | `#FFFCF6` | `#EAE3D6` |
| `paper-edge` | `#DCCCBE` | `#8B8174` |
| `ink` | `#23252A` | `#1E2025` |
| `red` | `#BC3240` | `#AE2D3A` |
| `tint-black` (disc behind black pips) | `#D5E8E2` | `#C9E0DA` |
| `tint-red` (disc behind red pips) | `#F9DCD6` | `#F2CDC6` |

**Solitaire (game colours, §13)**

| Token | Light | Night | What it colours |
|---|---|---|---|
| `table` | `#EEDDD3` | `#181F28` | the board |
| `table-print` | `#E6CFC3` | `#1E2733` | the big faint circle, lower left |
| `table-print2` | `#EAD6CB` | `#1B232E` | the smaller faint circle, right |
| `slot` | `#E5CEC1` | `#121820` | empty places |
| `slot-mark` | `#C9AC9E` | `#2F3B48` | the faint marks in empty places |
| `hud` | `#4A3C39` | `#EBDDD4` | screen title |
| `hud-soft` | `#705E58` ¹ | `#7F8B98` | move count under the title |
| `back` | `#2D6A66` | `#22504C` | card back |
| `back-edge` | `#1C4643` | `#0F2C2A` | card back edge strip |
| `back-line` | `#F7E4DC` | `#F3B6AE` | the thin inner rule on the back (at 55 % opacity) |
| `back-mark` | `#F2C2BB` | `#F3B6AE` | the big circle on the back |
| `sol-cover` | `#2D6A66` | `#1F4744` | home cover |
| `sol-cover-edge` | `#1C4643` | `#0D2422` | cover edge strip |
| `sol-circle` | `#F2C2BB` | `#F3B6AE` | cover circle, drawing fill |
| `sol-draw` | `#1F4E4B` | `#173836` | cover line drawing |
| `sol-title` | `#FFF6EF` | `#F6E9E1` | cover title and tags |
| `sol-line` | `#F2C2BB` | `#F3B6AE` | the cover's inset rule (at 50 % opacity) |
| `win-circle` | `#F2C2BB` | `#F3B6AE` | circle on the win card |
| `win-draw` | `#2D6A66` | `#22504C` | the sun drawing on the win card |

**Sudoku** (cover, §7.2)

| Token | Light | Night |
|---|---|---|
| `sd-cover` | `#CDDFBD` | `#2B4130` |
| `sd-cover-edge` | `#A3BC8F` | `#14221A` |
| `sd-circle` | `#F4EDC4` | `#D3DFA6` |
| `sd-draw` | `#2F4A2A` | `#2B4130` |
| `sd-title` | `#24331F` | `#E3EFD8` |
| `sd-line` | `#8BA878` | `#6F916C` |

`sd-title` on `sd-cover`: 9.5 : 1 light, 9.3 : 1 night; `sd-draw` on `sd-circle`: 8.3 : 1 and 7.8 : 1.

**Minesweeper** (cover and board, §13.2)

| Token | Light | Night |
|---|---|---|
| `ms-cover` | `#CADDF0` | `#22324A` |
| `ms-cover-edge` | `#97B3CF` | `#0F1826` |
| `ms-circle` | `#F5E4B0` | `#EAD79C` |
| `ms-draw` | `#2A3A4C` | `#22324A` |
| `ms-title` | `#24313F` | `#DCE8F5` |
| `ms-line` | `#7F9DBC` | `#5D7DA3` |
| `ms-table` | `#E4DDD3` | `#2A2724` |
| `ms-hud` | `#2E2B27` | `#EDE6DC` |
| `ms-tile` | `#EAE5DE` | `#48423A` |
| `ms-bevel-light` | `#F8F5F0` | `#625B51` |
| `ms-bevel-dark` | `#ADA394` | `#1E1C19` |
| `ms-hollow` | `#DCD5CA` | `#1C1A18` |
| `ms-grid-line` | `#2E2B27` at 16 % | `#000000` at 45 % |
| `ms-frame` | `#ADA394` | `#1E1C19` |
| `ms-flag` | `#BC3240` | `#FF7A70` |
| `ms-flag-pole` | `#2A3A4C` | `#F1EBE2` |
| `ms-mine` | `#2A3A4C` | `#DCE8F5` |
| `ms-exploded` | `#BC3240` | `#AE2D3A` |
| `ms-n1` … `ms-n8` | §13.2 | §13.2 |

**Chess** (board and pieces, §13.4; everything else reuses the tokens above)

| Token | Light | Night |
|---|---|---|
| `ch-wood-light` | `#EBD4B0` | `#917A5C` |
| `ch-wood-dark` | `#BC8D60` | `#634C38` |

The cover tokens (`ch-cover` …) are open (§17).

### 3.3 Why these colours

- **Not green.** Bright casino green is what makes Solitaire apps look cheap and alike. The
  table is blush sand: calm under cards, warm, and it lets the teal backs stand out (4.7 : 1).
- **Pastels at one lightness.** Every pastel sits at about the same lightness, so any two of
  them look printed by the same printer. That is what lets each game have its own colours
  while the app still looks like one set.
- **Strong ink only where it matters.** The only saturated colours on screen are the card ink
  and card red, so the eye goes to rank and suit first.
- **Warm shadows.** Light-mode shadows are a warm brown at low opacity (`rgba(112,72,56,.16)`),
  never neutral grey, which would look dirty on blush.

## 4. Material: edges, light, texture

### 4.1 Edge strips (thickness)

Every object that lies on the table is drawn twice: first its **edge colour**, offset straight
down by the edge height, then its **face** on top. Both have the same rounded rectangle. No blur
on the edge: it is a crisp, solid strip, like the cut side of card stock.

| Object | Edge height | Edge colour |
|---|---|---|
| Card face | 2 pt | `paper-edge` |
| Card back | 2 pt | `back-edge` |
| Chip | 3 pt | `chip-edge` |
| Play button | 5 pt | `accent-edge` |
| Win card | 5 pt | `paper-edge` |
| Game cover | 6 pt | `<game>-cover-edge` |

**Pressing** a button pushes it down onto its edge: the face moves down by the edge height and
the edge strip disappears (§10.6). That is the whole button feedback. No ripple, no colour
change.

### 4.2 Shadows and light

The lamp is above, slightly top left. Under the edge strip, each object casts one soft shadow
down and a little to the right. In CSS terms (x, y, blur, colour):

| Object | Resting shadow | Lifted / pressed |
|---|---|---|
| Card | `1 3 5 shadow` | lifted: `3 13 18 rgba(60,40,30,.24)` light, `2 14 18 rgba(0,0,0,.5)` night |
| Chip | `0 6 10 shadow` | pressed: `0 2 4 shadow` |
| Play button | `0 12 20 shadow` + `0 0 30 glow` | pressed: `0 3 6 shadow` |
| Cover | `0 16 26 shadow` + `0 0 40 glow` (Solitaire) | pressed: `0 8 14 shadow` |
| Win card | `0 18 30 rgba(0,0,0,.22)` | — |

A card in a pile does **not** stack shadows: only the card's own resting shadow is drawn, and
piles show their height by rising instead (§8.4). Stacked soft shadows make piles look muddy.

**Slots** (empty places) are hollows: fill `slot`, then an inner shadow at the top
(`inset 0 1.5 2 rgba(0,0,0,.10)`) and a thin light rim at the bottom
(`inset 0 -1 0 rgba(255,255,255,.18)`). No edge strip, no outer shadow.

### 4.3 Paper grain

One small tile of paper grain is laid over every printed surface: the home background, the
table, card faces, covers and the win card (card backs, chips and buttons too in the mockup, via
their parent; keep it on large surfaces at least). It should be **felt more than seen**.

The tile is generated in code, once, at start-up, from a fixed seed (no image file):

- 160 × 160 px, transparent.
- For each pixel, draw a random value `v`. If `v < 0.55` the pixel is dark (RGB 60, 60, 60)
  with alpha `random × 15` (out of 255); otherwise it is light (RGB 255, 255, 255) with alpha
  `random × 12`.
- Then 26 short "fibres": quadratic curves 4–13 px long at random angles, stroke
  `rgba(90,60,50,.05)`, width 0.6 px.
- Tile it (repeat) over the surface, on top of the surface colour, at full opacity. The same
  tile is used in light and night.

Use a seeded generator so the grain is identical on every run (in the app layer the engine's
`Rng` with a constant seed is fine). Generating it costs a few milliseconds once; drawing it is
one image shader.

### 4.4 Printed background circles

The home screen and the table each carry **two huge, very faint printed circles**, flat discs
in a colour just off the background. They are the "subtle touch that changes it up a little":
they break the flat field without adding anything to look at. They never move.

Positions at a 390 pt wide screen (scale them with the width; let them run off the edges):

| Where | Circle 1 | Circle 2 |
|---|---|---|
| Home (colour `bg-print`) | Ø 520, left −230, top 420 | Ø 220, left 300, top −60 |
| Board (below the 78 pt top bar; colours `table-print`, `table-print2`) | Ø 560, left −250, top 330 | Ø 250, left 235, top 150 |

## 5. Type

- **One bundled font: Nunito** (SIL Open Font License), approved by the maintainer in December
  2026. It is a soft, rounded sans that gives the whole app the toy-like voice of the mockup on
  every platform; Android has no rounded system font, and Flutter can't reach iOS's SF Rounded.
  Ship **one variable font file** (weight axis, covering 400–900) **subset to Latin**, about
  0.1 MB, with its licence file. It is bundled as `assets/fonts/Nunito-Latin.ttf` (family
  `Nunito`, about 90 KB) with `assets/fonts/OFL.txt`; docs/ARCHITECTURE.md R5 and its repo-rule check
  allow exactly this one font.
- **Weights:** 700 for labels, 750–800 for card ranks, the Play label, the win headline and
  numbers. Never thin or light weights.
- **Spaced small caps:** labels are drawn in capitals with wide tracking. Write the ARB strings
  in normal case and upper-case them in the widget (English only for now; use the locale-aware
  `toUpperCase`). Letter spacing in Flutter is absolute, so `letterSpacing = fontSize × em`.
  Because tracking adds space after the last letter, add the same amount as left padding to keep
  centred labels centred.
- **Numbers:** tabular figures (`FontFeature.tabularFigures()`) for moves, time and stats.

| Text | Size | Weight | Tracking | Colour | Case |
|---|---|---|---|---|---|
| Wordmark "Plain & Simple" | 12 | 700 | 0.34 em | `chrome` | caps |
| Wordmark "Games" | 10 | 400 | 0.34 em | `chrome-soft` | caps |
| Cover title ("Solitaire") | 25 (23 if long, e.g. "Minesweeper") | 700 | 7 pt (5 pt if long) | `<game>-title` | caps |
| Cover subtitle ("Klondike · Draw one") | 10 | 600 | 3 pt | `<game>-title` at 70 % | caps |
| Cover tags ("Nº 1", "1 player") | 10 | 700 | 2.5 pt | `<game>-title` at 75 % | caps |
| Play button | 15 (12 when disabled) | 800 | 0.32 em | `on-accent` | caps |
| Footer | 9.5 | 400 | 0.3 em | `chrome-soft` | caps |
| Screen title ("Solitaire") | 12 | 750 | 0.34 em | `hud` | caps |
| Move count ("12 moves") | 9.5 | 400 | 0.28 em, tabular | `hud-soft` | caps |
| Chip label | 11 | 750 | 0.2 em | `chip-ink` | caps |
| Card rank | 16 at a 48 pt card (33 % of card width) | 800 | −0.04 em | `ink` / `red` | as is |
| Win caption ("Solitaire") | 11 | 750 | 0.36 em | `ink` at 55 % | caps |
| Win headline ("Well played") | 26 | 800 | 0.02 em | `ink` | sentence case |
| Win numbers | 20 | 800 | tabular | `ink` | — |
| Win number labels ("Time", "Moves") | 9 | 700 | 0.26 em | `ink` at 55 % | caps |
| Body (About page, a confirmation's message) | 14, line height 1.4 | 600 | — | `ink` | sentence case |
| Confirmation question ("Start a new game?") | 18 | 800 | 0.02 em | `ink` | sentence case |

UI text follows the system text scale; **card indices do not** (docs/ARCHITECTURE.md §8): they are
sized from the card.

## 6. Cards

### 6.1 Size and proportion

Card aspect ratio **48 : 68** (1 : 1.4167). In portrait the card width comes from the screen:
`cardWidth = (screenWidth − 2 × 10 − 6 × gap) / 7`, with `gap = cardWidth × 0.118` (5.7 pt at a
48 pt card). At 390 pt that gives 48 × 68 pt cards. All measurements on a card scale with its
width; the table below gives them at 48 × 68 and as fractions.

### 6.2 Face

![A card face and a card back, from the board screenshot](look/board-playing-light.webp)

| Part | At 48 × 68 | As a fraction | Notes |
|---|---|---|---|
| Face | full card, radius 6 | radius 0.125 w | fill `paper` + grain; edge strip 2 pt `paper-edge`; resting shadow |
| Rank | at (4, 3), size 16, weight 800 | x 0.083 w, y 0.044 h, size 0.333 w | `ink` or `red`. "10" must fit: tracking −0.04 em |
| Corner suit | 12 × 12 at top right, 4 pt in from the right, 4 from the top | 0.25 w | the suit shape (§6.4), same ink |
| Centre disc | Ø 30 at (9, 27) | Ø 0.625 w, top 0.40 h | `tint-red` for ♥ ♦, `tint-black` for ♠ ♣ |
| Centre pip | 16 × 16, centred in the disc | 0.333 w | number cards and aces: one suit shape, same ink |
| Court drawing | 22 × 22, centred in the disc | 0.458 w | J, Q, K: a line drawing (§6.4), stroke 7 in a 100-unit box, round caps and joins, same ink |

Rank and suit are both at the **top**, so they read when the card is covered by the next card
in a column (face-up overlap 21 pt). There is no bottom index. Number cards carry **one** pip in
the disc, not the classic pip pattern: the rank in the corner is the information, the disc is
the decoration.

**Red vs black** is told by three cues, so colour is never the only one: the ink (`red` vs
`ink`), the suit shape, and the disc tint (warm rose vs cool teal mist).

### 6.3 Back

| Part | At 48 × 68 | Colour |
|---|---|---|
| Base | full card, radius 6 | `back`, edge strip 2 pt `back-edge`, resting shadow |
| Inner rule | inset 3 pt, radius `max(2, radius − 2)`, stroke 0.9 | `back-line` at 55 % |
| Big circle | Ø 28 (r 14), centre (24, 34) | `back-mark` |
| Ring | r 7, stroke 1.6 | `back` |
| Centre dot | r 2 | `back` |

So the back reads as "deep teal card with a blush target". It is the same in every game that
uses cards; only the colours come from the game.

### 6.4 Drawings (our own artwork)

All drawings are our own, simple, and drawn in code from these paths. Each path is in a
100 × 100 box (scale it to the size you need). Use them as they are.

```text
Spade  M50 6C60 24 90 38 90 60C90 74 80 82 69 82C61 82 56 78 53 72C54 82 58 89 66 94L34 94C42 89 46 82 47 72C44 78 39 82 31 82C20 82 10 74 10 60C10 38 40 24 50 6Z
Heart  M50 90C22 70 6 54 6 34C6 19 17 9 30 9C40 9 46 15 50 23C54 15 60 9 70 9C83 9 94 19 94 34C94 54 78 70 50 90Z
Club   M50 8a19 19 0 1 1 0 38a19 19 0 1 1 0-38Z M28 38a19 19 0 1 1 0 38a19 19 0 1 1 0-38Z M72 38a19 19 0 1 1 0 38a19 19 0 1 1 0-38Z M46 52L54 52C54 72 58 84 66 94L34 94C42 84 46 72 46 52Z
Diamond M50 5C60 22 74 38 90 50C74 62 60 78 50 95C40 78 26 62 10 50C26 38 40 22 50 5Z

King (crown, stroked)  M24 66 L19 33 L37 47 L50 24 L63 47 L81 33 L76 66 Z M26 78 L74 78
Queen (flower, stroked) M50 41a9 9 0 1 0 0.01 0Z M50 41C38 20 62 20 50 41 M59 50C80 38 80 62 59 50 M50 59C62 80 38 80 50 59 M41 50C20 62 20 38 41 50
Jack (quill, stroked)  M26 78C28 50 46 30 78 22C74 52 56 70 26 78Z M26 78L60 40
```

Suits are filled; court drawings are stroked (width 7 in the 100-unit box, round caps and
joins, no fill). Keep `Path` objects cached (docs/ARCHITECTURE.md §9, Painting).

## 7. Home screen

The home screen is **one printed cover per game, paged sideways**, with page dots and one big
Play button. Calm and bold, like the lid of a board-game box lying on a table.

![Home screen](look/home-light.webp)

### 7.1 Layout (at 390 × 844, top to bottom)

| Element | Position and size | Notes |
|---|---|---|
| Background | full screen, `bg` + grain + the two home circles (§4.4) | |
| Wordmark dot | Ø 22, centred, top 58 | `mark` colour, edge `0 2 0 chip-edge`, `glow` at night |
| Wordmark | "PLAIN & SIMPLE" / "GAMES" under the dot (10 pt gap) | §5 |
| Cover pager | top 128, height 470, full width; one page per game, 390 wide | pages snap; cover top at 22 inside the page |
| Cover | 290 × 400, centred, radius `radiusLid` (18) | §7.2 |
| Page dots | centred, top 614, 8 pt apart | 8 × 8 pill; the current one is 24 × 8 (§10.7) |
| Play button | 290 × 62, left 50, top 660, radius 16 | §7.3 |
| Footer | "NO ADS · NO TRACKING · NO NETWORK", centred, 34 from the bottom | §5 |

Scale with the screen: keep the cover width at about 74 % of the screen width and its 290 : 400
proportion; keep the vertical order and the gaps. On short screens shrink the cover first.

### 7.2 The cover

A cover is a flat box lid in its game's colours (`<game>-cover` etc., §13):

- **Face:** `cover` fill + grain, radius 18, edge strip 6 pt `cover-edge`, the cover shadow.
- **Inset rule:** a rounded rectangle 12 pt in from each side (radius `max(4, 18 − 8)` = 10),
  stroke 1.5 pt in `line` at 50 %. It makes the cover read as a printed lid.
- **Tags:** small caps at the top corners, 40 pt from the top: left "Nº 1" (x 28), right
  "1 PLAYER" (right edge at x 262). The game's number in the collection and its player count.
- **Big circle:** Ø 196 (r 98), centre (145, 170), fill `circle`.
- **Line drawing** inside the circle, stroke 4 pt in `draw`, round joins: for Solitaire two
  overlapping cards (62 × 88, radius 9, rotated −14° and +9°, filled `circle`) with a small spade
  on the left one and a heart on the right one (filled `draw`). For Minesweeper a 3 × 2 block of
  rounded tiles with a pennant flag on a pole and the digits 1 and 2.
- **Title** centred at 318 (h − 82), **subtitle** centred at 344 (h − 56). §5.
- **Released games get a playable cover.** A game that is announced but not out (Sudoku, in every
  build) gets a cover in the same print after the released ones, with "Coming soon" instead of
  Play (§7.4). The mockup's Minesweeper page (§1) carries a "NEXT RELEASE" sticker only to show
  how its cover will look; the app shows that cover once Minesweeper ships, without the sticker.
- **Sudoku** (coming soon) uses the `sd-*` sage colours (§3.2): a 120 pt 3 × 3 grid in `draw`, 4 pt
  outline and 2 pt inner lines, with the digits 5, 3, 8, 1 and 7 in Nunito 700.

### 7.3 Play button and opening a game

- **Play** is the screen's one accent element: `accent` fill, 5 pt `accent-edge`, label "PLAY".
- **Opening:** tapping the cover or Play presses it (§10.6, 110 ms), then the home screen
  cross-fades to the game (§10.8). A game that has no game in progress deals (§10.4) 200 ms
  after the screen appears; a saved game simply appears as it was.

### 7.4 With more games

One page per entry in the registry's `games` list (plus `debugGames` in debug builds), in
registry order. After them come the registry's `comingSoon` covers, in every build: they look the
same, but the quiet label "COMING SOON" (`chrome-soft`, chip-label type, in Play's place, same
height) replaces Play, the cover doesn't press, tapping it opens nothing, and a screen reader says
"Sudoku, coming soon". They count in the dots. With a single page there is one cover and no
dots. The dots grow with the number of pages. Each game gets its own cover colours
from the palette (§13) and its own line drawing; everything else on the cover is the same.

### 7.5 Landscape

Decided by the maintainer (December 2026). When lying side by side gives a bigger cover than
standing upright (a phone held sideways, a tablet in landscape), home lies side by side:

- **Two equal halves inside the safe area**, so a camera cutout on the side covers nothing.
- **Left half: the cover pager.** The cover is as tall as the half allows, 16 pt below its top
  and 32 above its bottom (room for the shadow), centred in the half. Swiping pages, as upright.
- **Right half: one column** in the upright order: the wordmark; then the page dots, Play and
  the About chip together (Play 62 tall, at most 290 wide and 12 pt in from each side, 18 below
  the dots; About 12 below Play); then the promise. The three groups are spread evenly over the
  height, 12 pt from its top and bottom.
- At the largest text on the shortest phones the column does not fit; it then shrinks as a
  whole rather than run off the screen (at 2× text on a 360 pt tall phone by under 5 %, so the
  touch targets come out near 42 pt). Up to 1.5× text nothing shrinks.
- Everything else is as upright: the cover, colours, background, sounds and motion.

## 8. Solitaire screen

![Solitaire board, light](look/board-playing-light.webp)

The game sheet (`docs/games/klondike.md`) defines the piles, the rules and what a tap does. This
section only says how it looks.

### 8.1 Layout (at 390 × 844)

**The game frame: every game's blueprint** (PO, December 2026, #121). Solitaire's measurements
are every game's; `lib/session/game_frame.dart` and `game_screen.dart` build them once:

- **Insets:** on each side the larger of the system's gesture zone and its padding (cutouts,
  bars) stays free. Upright a game's board may lie over the side zones when that makes it bigger,
  as chess's does (PO, December 2026): taps there are the game's, drags that start there stay
  the system's.
- **Upright:** a top bar of 78 pt with the status bar in it (lower under a taller status bar,
  taller for large text so the title clears the board): Home at its left, Statistics and
  Settings at its right, 14 pt in and 8 pt above its bottom; the title and the game's status
  line centred between them. The game's two chips lie 30 pt up (or clear of a taller inset),
  one at the bottom left and one at the bottom right, 18 pt in; the board keeps 86 pt free
  for them.
- **Sideways** (when the game's board gets bigger cards or cells that way, only on a screen
  wider than tall): no top bar. The game sizes its board first and the rails at the left and
  right take the width left, each at least as wide as the widest labelled chip at 1× text plus
  12 pt either side (larger text shrinks the chips, not the board). Home, Settings and
  Statistics at the top of the left rail; the game's bottom-right chip at the top of the
  right rail with the title 24 pt below its face; the game's bottom-left chip at the bottom of
  a rail, under a thumb. All carry their labels, as wide as their rail allows. Where the left
  rail is too low for the game's own chips under the three (Sudoku's toggles on a 360 pt tall
  phone with a status bar), Home, Settings and Statistics lie in one row across it, as icons,
  so every chip keeps its 44 pt.
- **Cards over the table:** the win card at its place of §9; a waiting card centred like a
  confirmation (§8.8). While one is up Settings and Statistics take no taps, and once the game
  is won the game's chips fade out (§9).

A game supplies its chips (or none), its title and status, its settings rows and statistics
blocks and its board, and may put its own things anywhere in the free space, the rails
included; it cannot move or restyle the shared parts. The rest of this section is Solitaire's
modification: Undo and Deal again as its chips, and its stock and waste in the deck's rail.

| Element | Position and size |
|---|---|
| Table | full screen, `table` + grain + the two board circles (§4.4) |
| Top bar | height 78 (includes the status bar), no background of its own: it is the table |
| Home chip | 44 × 44 icon chip, left 14, bottom of the top bar − 8 |
| Title | "SOLITAIRE" centred in the top bar, move count under it (5 pt gap) |
| Settings chip | 44 × 44 icon chip (a small gear or three sliders), right 14, level with the home chip; opens the settings menu (§8.6) |
| Board | starts at y 78 |
| Top row | y 14 on the board, by the Deck setting (§8.6). **Right** (the default): the four foundations in columns 1–4, waste (column 5), column 6 kept for its fan, stock (column 7); with draw 1 there is no fan, so the waste lies in column 6, next to the stock. **Left**: stock (column 1), waste (column 2), column 3 kept for its fan, the foundations in columns 4–7. Either way the foundations read ♣ ♦ ♥ ♠ from left to right and the draw-3 fan steps **right**, half a card at a time (§8.3) |
| Columns | y = 14 + card height + 22 |
| Bottom buttons | chips sitting **on the table**, 30 from the bottom: Undo on the left (18 in), Deal again on the right (18 in); Undo is faded while there is nothing to undo (§10.6) |

There is **no bar** behind the bottom buttons and no toolbar strip: they are objects lying on
the table, like everything else. During the win they fade out (§9).

Columns reserve 86 pt at the bottom for the buttons before they squeeze (§8.4).

**Landscape** (decided by the maintainer, December 2026). When a board wider than tall gets
bigger cards lying sideways than upright, it lies sideways (a near-square window stays
upright). Held sideways in both hands, the thumbs rest at the lower corners: the stock, tapped
most, lies under one thumb and Undo under the other; the chips used rarely sit at the top. From
left to right, with the deck on the right (the default, §8.6):

- **Left rail**: Home, settings and Statistics stacked at the top (the menu opens under the
  settings chip), Undo at the bottom.
- **The four foundations** in one column, ♣ ♦ ♥ ♠ from the top, a card gap (0.118 w) apart,
  a quarter card (0.25 w) from the columns.
- **The seven columns**, from the top down to 10 pt above the bottom. There is no top bar
  and no reserved bottom strip.
- **Right rail**: Deal again at the top; the title and move count centred under it, 24 pt
  below its face (clear of its shadow). At the **bottom**, side by side on one line: the
  **stock** in the corner, 12 pt from the edges, level with Undo across the screen, and the
  **waste** inward of it, leaving room for the draw-3 fan, which steps right toward the stock
  and ends a card gap short of it. With draw 1 there is no fan: the waste lies a card gap
  from the stock, as with the deck on the left; the rail and the cards keep their size.

In the rails all five chips carry their labels, icon and label as in §5 (PO, December 2026),
and are as wide as the widest, so they line up; icon and label start at the chip's left
padding, so the icons stand in one line. Each rail is as wide as the wider of: those chips plus
12 pt either side (about 175 pt in English, measured at 1× text, so larger text shrinks the
chips rather than the cards), and stock, waste and fan (3.118 w) plus 12 pt either side. Both
rails are equally wide. The foundations and columns sit centred between the rails; they start
10 pt from the top. The chips and the title shrink rather than run onto the cards.

Card widths this gives: about 52 pt at 844 × 390, 54–57 pt on a 412 pt tall Android phone,
45 pt on an iPhone (47 pt side insets) or a 360 pt tall phone. A 4:3 tablet gets bigger cards
upright, so it lies upright.

- **Deck: Left** mirrors the piles: stock in the bottom-left corner of the left rail, under
  Home, settings and Statistics, the waste right of it, fanning right toward the columns; the
  foundations right of the columns, the columns moving left with them. **Undo moves to the
  bottom of the right rail**, under the title, so the thumb busy with the stock has no chip beside it. Home,
  settings, Statistics, Deal again and the title keep their places; the columns keep their
  order.
- A column that would run past the bottom squeezes its **face-down** steps first, down to
  0.05 h, and only then its face-up ones, down to 0.29 h (§8.4), so the face-up corners stay
  readable.
- The card size is the largest that fits the width (both rails, the foundations and their gap,
  the seven columns) and, in the height, the foundations (four cards and the margins) and the
  worst-case column (six face-down cards at 0.05 h under thirteen face-up ones at 0.29 h).

### 8.2 Empty places

Every empty place is a slot (§4.2) the size of a card, with a faint mark in `slot-mark`:

| Place | Mark |
|---|---|
| Stock | a recycle arrow (an open circle with an arrow head), 22 pt, stroke 2, round caps. Tapping it recycles the waste |
| Waste | a small ring, r 5.5 in a 24 box, stroke 2 |
| Foundations | **the suit of that foundation**, 20 pt, filled. The order is the game sheet's: ♣ ♦ ♥ ♠ (piles 2–5, `docs/games/klondike.md` §3) |
| Columns | the letter K (the only card that may go there), 15 pt, weight 700 |

### 8.3 Stock and waste

The stock is a face-down pile; the waste shows its top card (draw 1) or the fanned cards of the
last draw (draw 3, as the game sheet says). The fan always steps **right**, 0.5 w a card, on
either deck side and either way up: a card under the top one shows its left strip, so its rank
reads whole in its red or black ink (a "10" ends at 0.47 w, §6.2). The suit stays hidden under
the next card; rank and colour are what a draw-3 player plans with (PO, December 2026).

### 8.4 Pile height and column overlap

- **Stock, waste:** the pile rises by 1 pt for every 6 cards (each card is drawn 1 pt higher
  than the one six below it), so a full stock has visible height.
- **Foundations:** rise by 1 pt per 4 cards.
- **Columns:** face-down cards overlap by 10 pt (0.147 h), face-up cards by 21 pt (0.31 h).
  When a column would run into the reserved bottom area, the face-up spacing shrinks evenly
  down to a minimum of 20 pt (0.29 h), so the corner index (§6.2) always stays readable;
  upright, face-down spacing never shrinks (sideways it gives way first, §8.1 Landscape). Where
  even that doesn't fit, the cards get smaller instead.

### 8.5 Selection, illegal taps

There is no selected state. A tap moves the card at once (game sheet) or, when nothing is legal,
the card **shakes** (§10.5) with the "can't" sound. No red flash, no outline, no toast.

### 8.6 Settings menu

The settings chip (top right) opens a small **printed card** that drops onto the table under
the chip: `paper` + grain, radius `radiusLid`, 5 pt `paper-edge` edge strip, the win card's
shadow, 16 pt padding, right-aligned under the chip, about 270 pt wide. It holds the toggles
only, one per row, each row at least 44 pt tall:

| Row | Control | Notes |
|---|---|---|
| Draw | two-way switch: "1" / "3" | applies at once; mid-game it asks first (game sheet §2) |
| Deck | two-way switch: "Left" / "Right" | the game's own; applies at once (the stock, waste and foundations jump to their places, §8.1); not a rule, no stats split. Right by default |
| Sound | on / off | app-wide |
| Look | two-way switch: "Day" / "Night" | app-wide, every screen at once; neither lit means Auto, which follows the system (§12) |

The game's own rows come first (Solitaire: Draw, then Deck); a 1 pt `paper-edge` line separates
them from the app-wide rows below. No headings: the line says it. There is no settings chip on
the home screen; the app-wide rows appear in every game's menu.

- **Switches look like printed chips:** a row of small chips side by side in a hollow (a slot,
  §4.2); the chosen one is raised with its 3 pt edge in `accent` with `on-accent` text, the
  others lie flat in the hollow, `chip-ink` at 70 %. Choosing one presses it in (§10.6) with the
  `press` sound.
- **The rows are equal.** Row labels are small caps (11 pt / 750 / 0.2 em, `ink`),
  left-aligned in one column; the switches start at the same x in a second column. Every chip
  is as wide as the widest label of all the chips, so the switches are equally wide. Where a
  switch no longer fits beside its label (large text, three choices), all of them drop under
  their labels together and fill the card, each switch divided evenly, so both edges line up;
  a label then lies 6 pt above its switch and 14 pt under the row before it. The card grows for
  three choices, up to as far from the other side of the screen as its chip is from its own:
  upright from the Home chip to the settings chip. A menu taller than the room below the chip (stacked rows on a sideways phone)
  stops 10 pt above the bottom of the safe area and scrolls.
- **Tap the lit one again for Auto.** Look has no Auto chip: with neither Day nor Night lit the
  app follows the system. Tapping the lit chip again turns it off, back to Auto. The Look row
  tells screen readers so; each chip says whether it is selected.
- The menu opens in 160 ms (it lifts in from 8 pt higher, scale 0.97 → 1, opacity 0 → 1) and
  closes the same way backwards. Tapping outside it or the chip again closes it. No dimmed
  backdrop: the table stays as it is.
- Changes apply at once and are saved; there is no OK button.

### 8.7 Auto-complete

There is no Finish button. When the player's move makes the game sheet's auto-complete
available (stock and waste empty, every card face up), the remaining cards fly up by themselves
one by one as normal moves (§10.1), 60 ms apart, then the win (§9). With reduced motion the
board jumps straight to the end.

### 8.8 Confirmations

A question to the player ("Start a new game?" before Deal again abandons a started game,
"Reset statistics?") is a **printed card** like the win card, never a system dialog: `paper` +
grain, radius `radiusLid` + 2, the 5 pt `paper-edge` edge strip and the win card's shadow,
about 280 pt wide, 22 pt padding, centred on the screen. Top to bottom: the game's name as a
win caption, the question (§5, confirmation question), one line of body text saying what
happens, and two chips side by side: **Cancel** (paper) and the action (`accent`, named after
what it does: "Deal again", "Reset"). It fades in and out in 160 ms; no dimmed backdrop.
System back and a tap outside answer Cancel.

**Only one printed card lies over the table at a time.** Two paper cards on top of each other
read as one muddle (where does one end?), and a dimmed backdrop is the system-dialog look this
sheet avoids. So a question asked from the table (Deal again) gets its own card, as above, but
a question asked from inside a card is asked **on that card**: its contents cross-fade to the
question while the card eases to the new height (160 ms, ease; at once with reduced motion),
like turning the card over in the hand. Cancel, the action, back or a tap outside turn it
back.

The stats panel has its **Reset** chip, flat like About on the home screen (it is rarely wanted), beside its Close chip (`accent`), faded (§10.6)
while nothing is recorded. Reset turns the panel into the question; Reset there clears the
game's statistics for every draw mode and turns it back to the stats, now at zero. The game on
the table still counts when it ends.

## 9. Win

![The win card over the cascade](look/win-light.webp)

A warm, small moment, in three parts:

1. **Cards fly home.** Any cards still out reach the foundations by auto-complete (§8.7).
2. **The cascade** (our own drawing of the classic bouncing-card effect). One card every 125 ms
   leaves the top of a foundation, cycling from the rightmost foundation to the left, so the
   kings go first. Each card is thrown sideways and falls:
   - start speed: horizontal ±(1.4 … 4.4) pt per frame (random sign), vertical −(1 … 6);
   - gravity 0.42 pt per frame², per 1/60 s; scale the step by the real elapsed time (cap it at
     2.5 frames) so it runs the same at any frame rate;
   - it bounces on the floor (bottom of the board − card height − 6 pt), keeping 72 % of its
     vertical speed, with a very soft tap sound on hard bounces (at most one every 60 ms);
   - it leaves a **trail**: its position is recorded 30 times a second whatever the frame rate
     and the last 20 (two thirds of a second) are drawn, without a shadow, each fading by 9 % per
     1/60 s of age, so the trails are soft fading ribbons and never fill the screen; the card
     itself, on top of the trails, keeps its shadow;
   - it ends when it leaves the screen at the side. Random values come from a seeded generator,
     so the cascade is the same every time.
3. **The win card** rises 1.6 s after the cascade starts, in front of it: a printed card
   300 pt wide, centred, top 190 on the board, radius 20, `paper` + grain, 5 pt `paper-edge` edge
   and the win shadow. Contents, centred, 26 pt top padding, 22 pt sides and bottom:
   - caption "SOLITAIRE";
   - a circle Ø 96 in `win-circle` with a small sun line drawing in `win-draw` (a ring r 15 and
     eight short rays, stroke 5 in a 100 box), 16 pt above and 14 pt below;
   - the headline **"Well played"** (sentence case, §5);
   - time and moves side by side, 28 pt apart (numbers 20 / 800 with small caps labels);
   - two chips 10 pt apart: "HOME" (paper chip) and "DEAL AGAIN" (the accent chip: the screen's
     one loud element).

   It rises from 60 pt lower, scale 0.96 → 1.01 → 1, opacity 0 → 1, in 320 ms
   (`cubic-bezier(.25,.8,.3,1)`), with the "place" sound.

A tap anywhere during the cascade skips it: the cascade stops and the win card shows at once.
When the cascade ends, nothing moves any more. The Undo and Deal again buttons on the table
fade out (180 ms) while the win card is up; the win card's own buttons take over.
The settings and stats chips stay in sight, unchanged, but take no taps while the win card is
up, so no menu or panel opens over it.

Other games use the same win card (with their own caption and a few stats), in the same
place, rising as their chips fade out, but no cascade.

## 10. Motion

Everything moves like card: it **lifts**, **slides**, **settles**. Every step is short. Nothing
moves when the player isn't doing anything: no idle animation, and no `Ticker` or timer runs
while the board is idle (docs/ARCHITECTURE.md §9). With reduced motion (§10.9) everything snaps.

### 10.1 A move (lift, slide, settle)

One card or a run of cards going to a new place, 190 ms, as a keyframe animation from the old
position to the new one:

| Time | Position | Lift | Scale | Shadow | Easing to the next key |
|---|---|---|---|---|---|
| 0 % | start | 0 | 1.00 | resting | `cubic-bezier(.3,0,.3,1)` |
| 20 % | 5 % of the way | up 8 pt | 1.07 | lifted | `cubic-bezier(.45,0,.2,1)` |
| 80 % | at the target | up 2.8 pt | 1.03 | lifted | `cubic-bezier(.3,0,.4,1)` |
| 100 % | at the target | 0 | 1.00 | resting | — |

- The moving card is drawn above everything else while it moves.
- A run moves together, each card 14 ms after the one below it, so the run ripples slightly.
- Very short moves (under 10 pt, e.g. a pile re-spacing) don't lift: a plain 140 ms slide.
- Sound: "place" (slide + settle) once per move, not once per card.

### 10.2 A flip

180 ms in two halves: the card squeezes horizontally to its edge (scale X 1 → 0, 70 ms,
ease-in), swaps face, and springs open (0 → 1, 110 ms, `cubic-bezier(.2,.9,.3,1.2)`, a slight
overshoot). The card exposed by a move starts flipping with that move. Sound: "flip".

### 10.3 Drawing from the stock

The drawn card makes a normal move (§10.1) from the stock to the waste and flips on the way.
A recycle sends the waste back as one quick group, face down, with the "deal" (riffle) sound.

### 10.4 The deal

The deal is the moment players liked most: the cards are dealt **by hand, row by row**:

- At the start all 52 cards lie face down as one pile on the stock place.
- Order: row 1 across all seven columns, then row 2 from column 2 to 7, then row 3 from column 3,
  and so on (28 cards).
- Each card makes a move (§10.1) with a higher lift (12 pt), **300 ms** per card, starting
  **26 ms** after the previous one, after an initial 80 ms. The last card of each column flips
  face up as it lands (290 ms into its move). The whole deal takes about 1.1 s.
- The "place" sound plays on every other card, so it sounds like dealing, not like a machine.
- **Deal again** while cards are on the table: first all 52 cards sweep back onto the stock
  place (220 ms each, 3 ms apart, face down, with the riffle sound), then the deal starts
  430 ms later.
- Taps during the deal are ignored; going home or the win finish it at once.

The deal and the win are the two big moments, and the only animations allowed to run longer
than ~200 ms (docs/ARCHITECTURE.md §9). Everything else stays short.

### 10.5 An illegal tap

The tapped card shakes sideways: x 0 → −3 → 3 → −1.5 → 0 pt in 170 ms, ease-out, with the
"can't" sound. No colour, no outline.

### 10.6 Buttons and covers

Pressing a chip, the Play button or a cover moves its face down by its edge height while the
edge strip shrinks to 0 and the shadow tightens (90 ms ease for chips and Play, 120 ms for
covers). On release it springs back. Navigation buttons (Home, Play, a cover) run their action
110 ms after the press, so the press is seen; Undo and Deal again act at once. Sound: "press".

A chip without an action (Undo with nothing to take back, Reset with nothing recorded) keeps its
place, shape and colours and fades to **50 %** opacity, face, edge, shadow and label together:
the printed chip, only paler. It doesn't press and makes no sound. No grey, no outline.

### 10.7 Paging the covers

Covers page by swipe (snapping to a page), by tapping a dot, or with the arrow keys. The current
dot widens from 8 to 24 pt and takes `dot-on`, the others shrink back (180 ms ease on width,
opacity and colour). Each page change plays the "flip" sound softly.

### 10.8 Changing screens

Home ↔ game: a cross-fade of 180 ms where the incoming screen also scales from 0.985 to 1.
No sliding pages, no hero animations.

### 10.9 Reduced motion

When the system asks for reduced motion (`MediaQuery.disableAnimations`): every move, flip,
deal, sweep and press is instant; the cascade is skipped and the win card simply appears; page
dots change without animating. Sounds still play.

## 11. Sound

Real **paper and card** sounds, short and quiet: soft snaps, slides and taps. No beeps, no
jingles, no music. Clips are our own: recorded on real card stock (a deck of cards, a board-game
box) or generated from filtered noise by a script in `tool/` (approved: the first set is
generated; recordings may replace clips later); mono WAV, a few kilobytes each, about 100 KB together (docs/ARCHITECTURE.md §9, Size), in
`assets/sounds/`. Two or three variants of the most frequent clips keep it from sounding
mechanical.

| Clip | What it sounds like | Plays on |
|---|---|---|
| `place` | a soft paper slide ending in a dry tap with a small thud | a move, a card landing (game sheet event `moved`, `toFoundation`) |
| `flip` | two dry flicks, very short | a card turning over, drawing (`flipped`, `drew`), a page turn on home |
| `deal` | a riffle | a new deal, a recycle (`recycled`), the sweep before Deal again |
| `cant` | two muted taps, low | an illegal tap |
| `press` | a cardboard thump | pressing a chip, Play or a cover |
| `win` | a long riffle, then a few quiet taps | the win (`won`); the bounce taps of the cascade |

The game sheet's event table names `place`, `flip`, `deal`, `win` and the "can't" sound; `press`
is the one extra clip. Sound is on by default, with a setting to turn it off.

## 12. Night edition

A designed dark version, not an inverted one: **a deep inky base with the pastels kept almost
as they are, so they glow a little.**

- It follows the system's dark mode (`MediaQuery.platformBrightness`) unless the player picks
  Day or Night in the settings menu's Look row (§8.6); that choice applies to the whole app.
- Backgrounds become ink: home `#12151C`, table `#181F28`. Slots are darker than the table.
- **Card faces stay paper**, dimmed to `#EAE3D6` rather than inverted, so the corners stay
  legible without glare; the ink stays dark.
- The teal accent turns into a light, glowing sea-glass teal `#7CC8BD` with dark text on it.
- A faint pastel halo (`glow`) sits on the Solitaire cover, the Play button and the wordmark
  dot, and nowhere else.
- Shadows get darker and stronger (`rgba(0,0,0,.42)`); edge strips get darker tones.
- The grain and the printed circles stay, in night colours.

See the night screenshots in §1 and every night value in §3.2.

## 13. Per-game colour, and Minesweeper

### 13.1 How a game picks its colours

The system (shapes, edges, light, type, motion, sound, the card faces and the app chrome) is
fixed. A game declares only its own colour tokens, all taken from the shared palette (§3.1):

- **Table:** `table`, `table-print`, `table-print2`, `slot`, `slot-mark`, `hud`, `hud-soft`.
- **Cover:** `cover`, `cover-edge`, `circle`, `draw`, `title`, `line`.
- **Card games also:** `back`, `back-edge`, `back-line`, `back-mark`.
- **Win:** `win-circle`, `win-draw`.

Each in a light and a night value. Solitaire's are in §3.2. Because every pastel sits at the
same lightness, the covers next to each other on the home screen still look like one set.

### 13.2 Minesweeper on the same system

Chosen by the PO on 2026-12-07 (D66) from drawn options, and **locked for now**: built as written,
then looked at again on a device. **A classic gapless grid on a modern board, on a stone table.**
The grid reads as Minesweeper (square cells, raised tiles, one sunken field); the app shows in the
board as one rounded card, the warm colours and the soft bevel. Sky and butter stay Minesweeper's
on the home cover; inside the game the table is **stone**, a warm greige from the paper family,
so the field is quiet and the numbers carry the colour. Sudoku's cover has its own sage tokens (`sd-*`, §3.2); its table and board are in §13.3.

- **Board:** the grid sits in one frame: an `ms-frame` border (3 pt at 36 pt cells), radius 8–10
  on the outer corners only, and the resting shadow. Inside it **no gaps** between cells.
- **Closed cell:** a square raised tile in `ms-tile` with a soft bevel: `ms-bevel-light` on the
  top and left, `ms-bevel-dark` on the bottom and right, about 8 % of the cell (3 pt at 36 pt,
  never under 1 pt). No radius. Tile and field are close in colour (§14): the bevel is the edge.
- **Open cells:** together one flat, sunken field in `ms-hollow`, divided by 1 pt
  `ms-grid-line` hairlines (right and bottom of each cell). Opening plays `flip` (one cell) or
  `deal` (an area).
- **Numbers:** the numeral alone, Nunito 800, about 0.58 × the cell, centred; **no disc**. Each
  count has its **own strong colour, readable by colour alone** (PO, D66), in the classic order;
  the numeral stays the second cue, so colour is never the only one. 2 and 3 also differ clearly
  in lightness (luminance 0.08 against 0.14) for red/green colour blindness.

  | Count | Light (on `ms-hollow`) | Night (on `ms-hollow`) |
  |---|---|---|
  | 1 blue | `#2459B5` | `#7FB2FF` |
  | 2 green | `#1E5A16` | `#8DD47A` |
  | 3 red | `#C8262F` | `#FF8A80` |
  | 4 navy | `#1F2A78` | `#B3BCFF` |
  | 5 rust | `#9A3A0C` | `#F2A66A` |
  | 6 teal | `#1E6E69` | `#7CC8BD` |
  | 7 ink | `#23252A` | `#F1EBE2` |
  | 8 grey | `#5E584F` | `#ADA69C` |

- **Flag:** a line-drawn pennant (pole `ms-flag-pole`, cloth `ms-flag`) straight on the closed
  tile, no disc; it lifts and settles like a card, with `place`. At night the cloth is lighter so
  it reads on the dark tile.
- **Mine:** a solid ball in `ms-mine` with eight short spikes and a small highlight (top left,
  lighter on a dark ball, darker on a light one), shown on open cells after a loss. **The mine that went off:** the same ball in `#FFFCF6` on
  an `ms-exploded` cell. **A wrong flag** (after a loss): the flag with an `ms-flag-pole` cross.
- **Screen:** the shared game frame (§8.1), with Flag (bottom left; sideways under the left
  thumb) and New game as its chips and no Undo; the board 14 pt inside its box, centred.
- **Win:** the same win card with time and board size, no cascade; the remaining mines show as
  flags (display only).
- **Small cells** (check on a device): fitted to a phone, an Expert board gives cells of ~12–15
  pt; the bevel scales with the cell (above), the hairlines stay 1 pt.
- **Open on a device:** at night the frame is close to the table (1.1 : 1) and only the shadow
  sets the board off; revisit with the look review after implementation.
- The drawn options are on the design page linked from the board's #113 (not in the repo).

Minesweeper's own sheet (`docs/games/mines.md`) decides its rules and layout; this is only its
look.

### 13.3 Sudoku on the same system

Chosen by the PO on 2026-12-09 (D74) from drawn options, Day and Night, on a live drawing of the
screen. **A classic grid printed on one card, on a pale sage table.** The cover's sage becomes the
table, paled; the board is one card like Solitaire's, and at night it is dark like Minesweeper's
board, with light ink (the PO rejected a light board on the dark table).

| Token | Light | Night | Use |
|---|---|---|---|
| `sd-table` | `#E3EADB` | `#1A221C` | the table |
| `sd-table-print` | `#DAE3D0` | `#1F2922` | the faint printed circles |
| `sd-board` | `#FFFCF6` | `#26312B` | the board card |
| `sd-board-edge` | `#DCCCBE` | `#0E1410` | its edge strip |
| `sd-cell-line` | `#D9CCBF` | `#3A4840` | cell lines (not the cover's `sd-line`, §3.2) |
| `sd-box-line` | `#4A3C39` | `#B4C4AE` | box lines |
| `sd-given` | `#23252A` | `#EEE7DB` | printed numbers |
| `sd-player` | `#2D6A66` | `#7CC8BD` | the player's numbers (the accent teal) |
| `sd-note` | `#7A6A63` | `#A3B2A1` | pencil marks |
| `sd-clash` | `#BC3240` | `#FF8A80` | a clashing number and its corner |
| `sd-select` | `#B9D2EC` | `#36537D` | the selected cell |
| `sd-peer` | `#EDF3FA` | `#2A3942` | its row, column and box |
| `sd-same` | `#D3E3F3` | `#2D4567` | the same number elsewhere, and its pencil mark |

- **Board:** one card, radius 10, its edge strip (4 pt at a 358 pt board) and the resting shadow.
  The grid sits 5 pt inside it. Cell lines 1 pt `sd-cell-line`; box lines 2.6 pt `sd-box-line` with
  round ends, across the whole grid. Sizes scale with the board; lines never under 1 pt.
- **Numbers:** Nunito, about 0.6 × the cell, centred. Printed numbers 800 in `sd-given`; the
  player's 700 in `sd-player`. Neither scales with the system text size (§5, like card indices).
- **Pencil marks:** Nunito 600, about 0.22 × the cell, mark `n` in its fixed place of a 3 × 3
  inside the cell (1 top left, 9 bottom right), `sd-note`. The selected number's mark is 800
  in `sd-given` on a small `sd-same` disc.
- **Selection** (sky): the selected cell `sd-select`; its row, column and box `sd-peer`; every
  other cell holding the selected number `sd-same`. The tints are flat fills under the lines.
- **Clash (C1):** the number turns `sd-clash` **and** its cell gets a small right triangle in
  the top right corner (0.3 × the cell a side) in `sd-clash`: a shape as well as a colour (§14).
  Printed numbers that clash are marked the same way.
- **Pad:** keys are chips (§8.6 chip tokens), numerals Nunito 800 at 22, Erase a chip label. A
  number that is on the board nine times goes to 40 % (it still works).
- **Win:** before the win card rises, the nine boxes lift about 7 pt and settle one after
  another, 70 ms apart, 420 ms each (about 1 s in all), then the shared win card (§9). Off with
  reduced motion. Sound: the shared `win`.
- **Screen:** the shared game frame (§8.1). Upright: the board in the box, the pad in two rows
  under it, the two toggles in one row under the pad with the same edges, Undo and New game
  (labelled) in the bottom corners. Sideways: the board between the rails, the pad in the right
  rail under the title, the toggles in the left rail above Undo (PO, 2026-12-09), with Home,
  Settings and Statistics in one row where that rail is low (§8.1).
- **Toggles** (Pen | Pencil, Cell first | Number first): two chips in a hollow, as the settings
  menu's switches; the chosen one raised in paper, the other flat, so the table keeps one loud
  element. Labels WRITE | NOTE (PO 2026-12-09: PEN | PENCIL read alike) and CELL | NUMBER. In Number first the picked key is the accent
  chip.
- **Contrast** (night, on `sd-board`): `sd-given` 11.0 : 1, `sd-player` 7.0, `sd-clash` 5.9,
  `sd-note` 6.1, box lines 7.4. On `sd-select`, `sd-player` is 4.0 : 1 in both editions (large
  bold numerals need 3 : 1). The board against the table is 1.2 : 1 at night: its edge strip
  and shadow set it off, as with Minesweeper's.
- The drawn options are on the design page linked from the board's #82 (not in the repo).

Sudoku's own sheet (`docs/games/sudoku.md`) decides its rules and layout; this is only its look.

### 13.4 Chess on the same system

Chosen by the PO on 2026-12-11 (D79) from drawn options, Day and Night: **line-detail pieces on a
printed board card, with the squares in wood.** It keeps Minesweeper's stone table and Solitaire's
card paper; the pieces are flat, inked and fine-lined, like the suits in §6.4. The shared palette
has no mid-tones, so the two wood tones are chess's own tokens (`ch-*`, §3.2); everything else
reuses existing tokens. The table and cover colour are **not decided** (open points, §17).

| Token | Light | Night | Use |
|---|---|---|---|
| `ch-wood-light` | `#EBD4B0` | `#917A5C` | the light squares |
| `ch-wood-dark` | `#BC8D60` | `#634C38` | the dark squares |

Reused, by role:

| Role | Light | Night |
|---|---|---|
| Table | `ms-table` (Stone) `#E4DDD3` | `ms-table` `#2A2724` |
| Board card | `paper` `#FFFCF6` | `ms-tile` `#48423A` |
| Its edge strip | `paper-edge` `#DCCCBE` | `ms-bevel-dark` `#1E1C19` |
| Coordinates | `hud-soft` `#705E58` | `chrome` `#EBDDD4` |
| Title, side-row labels | `hud` | `hud` |
| Black pieces' rim (night only) | — | `paper-edge` `#8B8174` |
| Last move | Butter `ms-circle` `#F5E4B0` at 85 % | `ms-circle` `#EAD79C` at 55 % |
| Move dot, capture ring | `ink` at 24 % | `paper` at 34 % |
| Check disc, check corner | `red` at 50 %; corner `sd-clash` `#BC3240` | `sd-clash` `#FF8A80` at 55 %; corner solid |

- **Size:** upright the board keeps 8 pt from the screen's sides, a 374 pt board on a 390 pt
  phone, over the system's gesture zones (§8.1). The side rows and the move list line up with
  the Home and settings chips, clear of those zones.
- **Board:** one card like Sudoku's: radius 10, its edge strip (4 pt at a 360 pt board) and the
  resting shadow, on the table. The squares sit in a **printed margin** of 12 pt, so a 360 pt board
  has squares of 42 pt. The eight files and ranks are printed in that margin, centred on their
  square: files under the board, ranks on the left, Nunito 700 at 0.2 × the square (8.4 pt). No square has a line, border or gap between it and the next.
  They follow the board's orientation (the player's side at the bottom, sheet §9).
- **Table and chips:** the shared game frame (§8.1): Home, Statistics and settings chips (§8.6
  chip tokens), Undo and New game in the bottom corners. Title "CHESS" with "LEVEL 3" or "2
  PLAYERS" under it.
- **Pieces:** the set called "line detail": slim, tall tournament shapes. Each piece is a flat
  fill inside an **ink outline** (6 units of a 100-unit box, round joins), with a few **printed
  inner lines** in the same family as the outline: the joints, the crown band, the bishop's slit,
  the knight's eye, cheek and mane (2.6 units, round caps). **Black pieces are ink with the
  lines in paper.** The knight faces left for both sides, as in printed diagrams. The six shapes
  are drawn in code as `Path`s from a 100-unit box (the paths themselves live in `lib/`, not
  here), cached per square size, and fill the whole square.

  | Piece | Fill | Outline | Inner lines |
  |---|---|---|---|
  | White, light | `paper` `#FFFCF6` | `ink` `#23252A` | `ink` |
  | Black, light | `ink` `#23252A` | `ink` | `paper` |
  | White, night | `paper` `#EAE3D6` | `ink` `#1E2025` | `ink` |
  | Black, night | `ink` `#1E2025` | **rim** `paper-edge` `#8B8174` | `paper` `#EAE3D6` |

  At night the black pieces get a thin light rim in place of the outline's ink, so they stay clear
  of the dark squares (without it they are 2.0 : 1 on dark wood). White pieces turn into the
  dimmed card paper, as card faces do (§12).
- **Material:** pieces have **one soft lamp shadow** (§4.2): `0.5 1.3 1.8 shadow` at a 42 pt
  square, scaled with the square. **No edge strip**: they stand on the board rather than lie on
  it, and a strip under a side view reads as a smudge. No gradients.
- **Move dot:** a filled circle, 0.30 of a square across, centred, on every square the selected
  piece may go to. **Capture ring:** a ring 0.87 of a square across with a line of 0.085, around
  the piece that can be taken; same colours as the dot. Neither covers the piece.
- **Last move:** both squares (from and to) tinted Butter, under the pieces.
- **Picked up:** the piece rises **8 % of a square** (3.4 pt at 42 pt) with the lifted shadow
  (§4.2: `1.5 5 6 rgba(60,40,30,.24)` light, `1.5 5 6 rgba(0,0,0,.5)` night, at a 42 pt
  square) and its square is tinted as the last move. A dragged piece keeps that height.
- **Check:** the king's square gets a red **disc** 0.9 of a square across under the king, **and**
  a small right triangle in the top right corner of the square (0.3 × the square a side), solid
  in the `sd-clash` colour: Sudoku's clash corner (§13.3), so the check is a shape as well as a colour
  (§14). The disc is under the king, the corner over the square, under the pieces.
- **Side rows:** a thin row above and below the board, as the sheet's §11 says. Label (BOT, YOU;
  in two players WHITE and BLACK) in the small caps label style (Nunito 750, 10 pt, 0.24 em
  spacing, `hud`), then the pieces that side has **captured at 20 pt**, in the captured side's
  colours, from the most valuable down, overlapping with a 13 pt step, then the material
  difference ("+1") in Nunito 800 at 11 pt, `hud-soft`. The thinking mark is in the bot's row.
- **Move list:** Nunito 700 at 13 pt with tabular figures, moves in `hud`, their numbers in
  `hud-soft`, straight on the table without a card. The newest move is `ink` on a Butter patch,
  radius 4, in the last move's colour. Upright one line as wide as the side rows and 24 pt high, 8 pt under
  the lower side row, between two hairlines (`hud-soft` at 30 %); sideways a table at most 200 pt
  wide under one hairline, rows 24 pt high.
- **Promotion picker:** opens over the pawn's square as a small printed card like the settings
  menu (§8.6): `paper` + grain, radius `radiusLid` (18), the 5 pt `paper-edge` edge strip and
  the win card's shadow. Four chips with their edges (`chip` tokens): queen, rook, bishop, knight,
  drawn as pieces in the mover's colours. No accent colour: nothing here is the one loud thing.
  Tapping outside cancels the move. Each chip is at least 44 × 44 pt.
- **Motion:** a moved piece slides about 150 ms; a captured piece fades (sheet §11); off with
  reduced motion (§10.9).
- **Contrast** (measured): the squares against each other are 2.05 : 1 light and 1.96 : 1 night;
  black pieces on dark wood 5.2 : 1 light, and at night the rim (2.1 : 1 on dark wood, 2.6 : 1
  on the board card) carries them; white pieces on light wood are 1.4 : 1 light, so the ink
  outline carries them, and 3.2 : 1 on night's light wood. Coordinates 6.0 : 1 light on `paper`,
  7.5 : 1 night on `ms-tile`. The move list: moves 7.8 : 1 light and 11.2 : 1 night, numbers
  4.5 : 1 and 4.3 : 1, the newest move on its patch 12.0 : 1 and 4.6 : 1. The board card on the stone table is 1.3 : 1 light and 1.5 : 1 night:
  its edge strip and shadow set it off, as with Sudoku's.
- **Never colour alone:** check has the corner; a move square and a capture have different
  shapes (dot, ring); the screen reader says all of it (sheet §11).

Chess's own sheet (`docs/games/chess.md`) decides its rules and layout; this is only its look.

## 14. Accessibility

Measured contrast (WCAG 2.x ratio) of the approved tokens:

| Pair | Light | Night |
|---|---|---|
| Card ink on paper | 15.0 : 1 | 12.8 : 1 |
| Card red on paper | 5.6 : 1 | 5.1 : 1 |
| Card ink on the black-suit disc | 12.0 : 1 | — |
| Card red on the red-suit disc | 4.4 : 1 | — |
| `chrome` on `bg` | 9.1 : 1 | 13.8 : 1 |
| `hud` on `table` | 8.0 : 1 | — |
| `chrome-soft` / `hud-soft` on `bg` / `table` | 5.3 / 4.6 : 1 (with `#705E58`) | 5.3 / 4.8 : 1 |
| Chip label on chip | 10.3 : 1 | 10.9 : 1 |
| Label on accent (Play) | 6.1 : 1 | 8.4 : 1 |
| Card back on table | 4.7 : 1 | 1.8 : 1 |
| Card paper on table | 1.3 : 1 | 13.0 : 1 |
| Minesweeper numbers on `ms-hollow` (bold, ≥ 18.7 px: large text, 3 : 1) | 3.8–10.5 : 1 | 7.2–14.6 : 1 |
| `ms-hud` on `ms-table` | 10.5 : 1 | 12.0 : 1 |
| `ms-mine` on `ms-hollow` | 8.0 : 1 | 14.0 : 1 |
| `ms-tile` on `ms-table` / on `ms-hollow` | 1.1 / 1.2 : 1 (bevel carries it) | 1.5 / 1.7 : 1 |
| `ms-flag` on `ms-tile` | 4.6 : 1 | 3.9 : 1 |
| Chess: light squares / dark squares (`ch-wood-*`) | 2.05 : 1 | 1.96 : 1 |
| Chess: black piece on dark wood | 5.2 : 1 | 2.0 : 1 (the rim carries it) |
| Chess: coordinates on the board card | 6.0 : 1 | 7.5 : 1 |

Rules that follow from it:

- **Card faces on the light table are close in lightness (1.3 : 1).** Their outline is carried
  by the edge strip and the shadow. Never drop either.
- **Night card backs are close to the night table (1.8 : 1).** Their outline is carried by the
  edge strip and the inner rule; keep both.
- Slot marks are faint on purpose (about 1.5 : 1): they are hints, not information. The
  information (which suit goes where) is also in the game's rules and the screen reader labels.
- Red vs black: never only colour (§6.2).
- Touch targets at least 44 × 44 pt. Cards are tapped as a whole.
- Every card and button has a screen-reader label from the ARB files ("seven of hearts",
  "face-down card", "Undo"), as the game sheets say.
- Reduced motion is honoured everywhere (§10.9).

## 15. Building it in Flutter

Notes for whoever implements this. They follow docs/ARCHITECTURE.md; when in doubt, it wins.

### 15.1 Where things live

- **Tokens** (§3.2) and the shared painters (card face, card back, slot, chip, edge strip,
  grain) live in `lib/retro/`. One immutable class of colour tokens with a `light` and a `night`
  instance, plus the shape tokens of §2.1. Read the night/light choice from
  `MediaQuery.platformBrightness`.
- A game's own colour tokens (§13.1) live with the game (`lib/games/<id>/`), until a second game
  needs the same thing (rule of two).
- The Material `ThemeData` of `lib/app.dart` takes its colours from the tokens, so dialogs and
  system UI match, but the game screens paint themselves and don't rely on Material widgets'
  looks (no `ElevatedButton` styling, no ripples).
- No new packages: everything here is `CustomPainter`, `Canvas`, `Path`, `BoxDecoration`,
  `AnimationController` and `ui.Image`.
- **Tablets** get no layouts of their own: `LargeScreenScale` (`lib/shell/`, applied once in
  `lib/app.dart`) draws the whole app bigger, by the shortest side ÷ 460 dp, at most 1.3×, so a
  tablet looks like a big phone (PO 2026-12-09: "a tad bigger"). Every screen lays out on the
  smaller size it reports; sizes in this sheet are those logical points. Phones are untouched.

### 15.2 Painting

- **Edge strip:** draw the rounded rectangle in the edge colour offset by the edge height, then
  the face on top. Don't use a `BoxShadow` with zero blur for it on cards: draw it, so it is
  crisp and the press animation can shrink it.
- **Soft shadows:** a `BoxShadow` for widgets, or a blurred `RRect` (`MaskFilter.blur`) in a
  painter, in the shadow token colour. Not `Canvas.drawShadow`: its Material elevation light
  doesn't match our one lamp. Cache the paints.
- **Inner shadow of slots:** clip to the slot's rounded rectangle and draw a blurred frame
  around it offset 1.5 pt down; then a 1 pt light line along the bottom inside edge.
- **Grain:** build the 160 × 160 tile once (§4.3) with `ui.decodeImageFromPixels`, keep the
  `ui.Image`, and paint it with an `ImageShader` (`TileMode.repeated`) over each surface.
- **Cards:** one widget per card, keyed by the card (docs/ARCHITECTURE.md §8), painted by a
  `CustomPainter` with cached `TextPainter`s for ranks (one per rank, colour and card size) and
  cached `Path`s for suits and court drawings (§6.4). `shouldRepaint` compares the card, its
  face-up state and the token instance.
- **Printed circles:** two `drawCircle` calls under everything; part of the table painter.
- **Labels:** upper-case in the widget, `letterSpacing = fontSize × em`, plus the same amount of
  left padding when centred.

### 15.3 Motion

- The layout function gives each card its target position; the screen animates each card from
  its old to its new position (docs/ARCHITECTURE.md §8). Build the move of §10.1 as a
  `TweenSequence` (position, lift, scale, shadow) on one controller per animated group, with
  per-card `Interval`s for the stagger.
- Animations run only after a move, a deal or the win, and their controllers stop when done:
  nothing ticks while idle.
- The cascade (§9) is one `CustomPainter` driven by a `Ticker` that runs only during the
  cascade. Draw trails as each card's recent positions, taken 30 times a second by elapsed time (keep
  the last 20 per card), with alpha falling by 9 % per 1/60 s of age, which looks like the
  mockup's fading canvas and is cheap. Draw the trail copies from a shadowless atlas, and free
  the atlas when the cascade ends or is cleared. Seed its random numbers.
- Reduced motion: check `MediaQuery.disableAnimations` and skip straight to the end state.

### 15.4 What to test

- Golden or painter tests for a card face, a card back and a slot in light and night at two
  card sizes.
- The layout at several screen sizes: columns squeeze but never overlap the bottom buttons;
  covers keep their proportion.
- No `Ticker` active when the board is idle (after a move, after the deal, after the win).
- Reduced motion: a move ends in its final state in the same frame.

### 15.5 App icon

The launcher icon is the look in one square: a paper card with a red heart in front of a teal
card back, both tilted, each with its edge strip and one soft shadow, on the blush-sand table
with one faint printed circle (light tokens only; the stores show one icon). Android gets an
adaptive icon (table background; cards foreground, about 51 dp, inside the 66 dp safe circle;
for themed icons a monochrome layer: the cards in one colour with the heart, the back's line
and a gap between the cards cut out) and the legacy square; iOS gets every size of its asset
catalogue, opaque. The heart is the cards' heart of §6. `tool/make_icon.py` renders all of them from these tokens and
reruns byte-identical; change the script, never the PNGs.

## 16. What we rejected, and why

Knowing what *not* to do matters as much as the spec. These were tried as mockups and turned
down by the maintainer:

- **Default bright green felt, casino style.** Looks cheap and like every other Solitaire app.
- **Everything equally loud:** many accents, bold colours everywhere, mixed styles, crowded
  screens, no single light or material. Keep one loud thing per screen (§2, rule 8).
- **A shelf of 3D game boxes** as the home screen, with lids that open. It was charming in a
  description but not liked on screen; replaced by the flat printed covers (§7).
- **A bottom toolbar strip.** Buttons sit on the table as objects instead (§8.1).
- **Calm "modern" flat designs** (all rounded, soft shadows, black text, system font, no point
  of view): felt bland, a "5-minute app". The printed-card material and the motion are what give
  this look its character.
- **Copies of anyone's art**: no Windows XP cards, no Balatro look. The bouncing-card win is our
  own drawing of a classic effect.
- **Themes / skins.** Jewel, kraft, two-ink riso and sea-glass colour sets were explored. The
  pastel look is the one and only look; skins are a non-goal (docs/ARCHITECTURE.md §1).

## 17. Decisions and open points

Decided by the maintainer (December 2026):

- **Game screen buttons:** Home, settings, Undo, Deal again. No Redo, no Restart (game sheet
  C12). Settings is a menu of toggles (§8.6).
- **Only released games are playable from home**; an announced game shows a "Coming soon"
  cover after them, in every build (§7.2, §7.4).
- **The deal and the win may run longer than ~200 ms** (§10.4, docs/ARCHITECTURE.md §9).
- **Nunito is bundled**: one Latin-subset variable file (§5).
- **Sounds are generated** by a script for now (§11).

Open:

- Time: the game sheet's stats keep time, and the win card shows it. A live clock on the game
  screen is not part of this look (it would tick every second); add one only if asked.
- The stats panel lives behind the square Statistics chip (three bars) beside the settings chip (§8.1); the About page
  behind the quiet About chip above the home footer (§7). There is no game code to copy: deals
  are not numbered for the player (game sheet §4).
- **Chess's table and cover colour (§13.4).** Lilac (reserve) is the obvious cover colour but has
  no edge tone and no exact night value; the table shown (Stone, as Minesweeper's) was only a
  placeholder in the drawings. The PO picks the colours; until then `ch-cover*` are not defined.
- Chess: whether the promotion picker keeps a caption (the drawings show one in the win caption
  style, and it could go).
- Chess: the pieces' lift height (8 % of a square) and the rule that pieces have no edge strip
  are drawn but not yet seen on a device; look again with the Minesweeper and Sudoku review.
- Chess: the coordinates pass 4.5 : 1 (6.0 and 7.5 : 1) but are small (8.4 pt); check them on a
  device, and on a sideways board (about 256 pt, squares of about 28 pt, coordinates under 6 pt).
