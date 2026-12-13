# Architecture

How Plain & Simple Games is built, and the rules that keep it that way. Read this before
changing code. How to work on the repo (workflow, review, checks) is in
[docs/CONTRIBUTING.md](CONTRIBUTING.md).

Rules marked **[checked]** are enforced by a test or script; breaking them fails CI.

---

## 1. Goals and hard rules

A collection of plain, classic games that open instantly and play by their classic rules, for
Android (F-Droid and Google Play) and iOS, from one Flutter codebase. Solitaire (Klondike) first,
then one game per release.

| # | Rule | In practice |
|---|------|-------------|
| R1 | No Google dependencies | No Play Services, Firebase, Play Core, ML Kit, AdMob, runtime font downloads. **[checked]**: package allowlist and a Google-library scan. F-Droid's scanner must also pass before a release (`tool/check.sh --apk` runs it and fails if fdroidserver is not installed). |
| R2 | No monetisation or tracking | No ads, analytics, crash reporting, accounts, purchases, notifications. |
| R3 | No network | No networking code anywhere. The Android release build has no `INTERNET` permission. **[checked]** |
| R4 | Plain games | Classic rules. No XP, unlocks, daily rewards or streak nagging. Undo, restart, stats and optional hints are fine. |
| R5 | Small | Graphics are drawn in code by default. Images only where they clearly beat code (e.g. illustrated court cards), as small PNG/WebP files in `assets/images/`, approved in an issue; about 300 KB for all images together. The look sheet's screenshots in `docs/look/` are documentation, never shipped. One bundled font: Nunito (SIL Open Font License), one variable file subset to Latin, in `assets/fonts/` with its licence (`OFL.txt`, the one non-image asset besides sounds, shown on the licence page). Every package needs a reason. **[checked]** |
| R6 | Light on CPU and battery | No game loop. Draw only when something changed. |
| R7 | Deterministic | Same deal + same moves = same game, on every device and every version. **[checked]** by each game's replay test and golden saves. |

Non-goals: online play, leaderboards, cloud sync, achievements, accounts, skins, sharing,
tablet-first layouts.

## 2. Repository layout

```
├── lib/                     the Flutter app: UI and platform only
│   ├── main.dart            opens storage, then runApp
│   ├── app.dart             MaterialApp: theme, localisation
│   ├── registry.dart        GameEntry + the list of games (one line per game)
│   ├── shell/               home screen, settings, stats, about
│   ├── session/             SessionController (core's Session + saving + lifecycle), settings
│   ├── games/<id>/          one folder per game: screen, layout, widgets, input
│   ├── kits/<kit>/          UI shared by 2+ games (rule of two, §9)
│   ├── retro/               theme tokens and shared painters
│   ├── platform/            storage channel, files, lifecycle, sound channel
│   └── l10n/                app_en.arb + generated app_localizations*.dart
├── core/                    pure Dart package plainsimplegames_core: NO Flutter, I/O or text
│   ├── lib/engine/          Rng, Fnv32, Rules, Session, SaveCodec, Clock, Stats
│   ├── lib/games/<id>/      one folder per game: state, moves, deal, rules
│   ├── lib/kits/<kit>/      logic shared by 2+ games (e.g. cards)
│   └── test/                tests; golden/<id>/ holds the frozen golden saves
├── test/                    app tests; test/repo_rules/ checks the rules of this document;
│                            golden/ holds the frozen settings and stats samples
├── android/ ios/            native shells: storage (and later sound) channels only
├── assets/                  sounds/ (short WAV effects), images/ (approved PNG/WebP only),
│                            fonts/ (Nunito, Latin subset, + OFL.txt)
├── docs/games/<id>.md       one design sheet per game: the choices it makes within these rules
├── docs/look.md             the look sheet: colours, shapes, type, motion and sound of every screen
├── docs/look/               screenshots for the look sheet (WebP, never shipped in the app)
├── tool/                    check.sh (every check), package allowlists, the scripts that
│                            make the sounds and the winnable-deal table
└── flutter-version          the exact Flutter version
```

New top-level folders under `lib/` or `core/lib/` need a change to this document first: there
is no `utils/`, `helpers/`, `common/` or `services/`. **[checked]**

## 3. Layers and allowed imports

Dependencies only point down: app → core, games and shell → session and kits → retro, platform,
l10n; in core, games → kits → engine. In detail **[checked]** by `test/repo_rules/`:

| Code in | May import (inside this repo) |
|---------|-------------------------------|
| `lib/main.dart`, `lib/app.dart` | anything in `lib/` and `core/` |
| `lib/registry.dart` | `lib/games/`, `lib/session/`, `lib/platform/`, `lib/l10n/`, `lib/retro/cover_art.dart` (the cover data only), `core/lib/engine/`, `core/lib/games/`, `core/lib/kits/` |
| `lib/shell/` | `lib/registry.dart`, `lib/session/`, `lib/kits/`, `lib/retro/`, `lib/platform/`, `lib/l10n/`, `core/lib/engine/` |
| `lib/games/<id>/` | its own folder, `lib/session/`, `lib/kits/`, `lib/retro/`, `lib/platform/`, `lib/l10n/`, `core/lib/engine/`, `core/lib/kits/`, `core/lib/games/<id>/` |
| `lib/kits/<kit>/` | its own folder, other `lib/kits/`, `lib/retro/`, `lib/platform/`, `lib/l10n/`, `core/lib/engine/`, `core/lib/kits/` |
| `lib/session/` | `lib/platform/`, `lib/retro/`, `lib/l10n/`, `core/lib/engine/` |
| `lib/retro/` | `lib/l10n/` |
| `lib/platform/`, `lib/l10n/` | nothing else in the repo |
| `core/lib/engine/` | nothing outside `engine/` |
| `core/lib/kits/<kit>/` | its own folder, other kits, `engine/` |
| `core/lib/games/<id>/` | its own folder, `kits/`, `engine/` |

The only files allowed directly in `lib/` are `main.dart`, `app.dart` and `registry.dart`; games
and kits each live in their own subfolder. `core/lib/` has no files of its own (no barrel file):
the app imports what it needs directly, e.g. `package:plainsimplegames_core/engine/rules.dart`.
Only `lib/platform/` uses `dart:io` and platform channels. **[checked]**

The two rules that matter most:

- **A game never imports another game.** Shared code moves into a kit. This keeps every game
  replaceable and makes single-game apps possible later.
- **`core` is pure.** It has no package dependencies and imports only `dart:core`, `async`,
  `collection`, `convert`, `math` and `typed_data` plus its own files: no Flutter, no `dart:io`,
  no `DateTime.now()`, `Stopwatch` or `dart:math` `Random`, no user-facing text. It returns
  enums and codes; the app turns them into words. **[checked]** by `core/test/purity_test.dart`.
  (Inside the pub workspace other packages would resolve from `core`, so the compiler alone
  doesn't stop them.)

## 4. The game contract

Every game implements one interface in `core/lib/engine/` (type parameters: **O** options,
**D** deal, **S** state, **M** move):

```dart
enum Outcome { playing, won, lost, drawn }

abstract interface class Rules<O, D, S, M> {
  String get id;                  // stable forever, e.g. 'klondike'
  int get rulesVersion;           // bump when a move's meaning changes on purpose

  O get defaultOptions;
  Object? encodeOptions(O o);     // JSON value
  O decodeOptions(Object? json);  // throws FormatException on bad input
  String? statsKey(O o);          // one of a fixed set per game; null = not counted

  D deal(O o, int seed);          // the ONLY random step; returns plain data
  Object? encodeDeal(D d);
  D decodeDeal(Object? json);     // throws FormatException on bad input
  S start(O o, D deal);           // deterministic; FormatException if deal doesn't fit o

  int encodeMove(M m);
  M? decodeMove(int code);        // null = not a valid move code
  bool isLegal(S s, M m);         // total: never throws
  S apply(S s, M m);              // pure: returns a new state, never mutates
  Outcome outcome(S s);
  int hash(S s);                  // uint32 FNV-1a over every field that affects legality
}
```

Principles:

- **One random step.** `deal` turns a seed into plain data (for Klondike: the deck order).
  Everything after it is deterministic, and saves store the deal itself, so changing the
  shuffle code never breaks a save.
- **Immutable states.** `apply` returns a new state and reuses the parts a move didn't touch.
  Undo is "go back one state"; a repaint check is `!identical(old, new)`.
- **Moves are small values.** An extension type over `int`, with typed getters. Encoding is the
  int itself; every code is non-negative and below 2^32.
- **Options vs preferences.** `start` copies into the state everything `apply` needs. Settings
  the player can change mid-game (flag mode, sound) never change what a saved
  move means: a move states its result, and the app decides which move a tap means.
- **Total functions on untrusted input.** Saved data can be garbage. `decodeMove` returns null,
  `isLegal` returns false, decoders throw `FormatException`, and so does `start` for a decoded
  deal that doesn't fit the decoded options (`SaveCodec` refuses that save); nothing else may
  throw.
- **A deal that waits for the first move.** Some games can only deal once they know the first
  move (Minesweeper: the first tap must open an area, and a no-guess board depends on where it
  starts). Such a game's rules also implement the optional interface
  `DealsOnFirstMove<O, D, M>` with `D dealOnFirstMove(O o, int seed, M first)`. Its `deal`
  returns an *empty* deal whose start state refuses every move: it can be shown and saved,
  never played. On the first move the app makes the real deal with `dealOnFirstMove` (off the
  UI thread; it may take a while), starts a new `Session` from it and plays that move as the
  first group, so live play is exactly deal → start → apply(first) and a save replays the same.
  `Rules` and `Session` don't change, and games that don't wait don't implement it.
- Things that exist only when a second game needs them (rule of two, §9): hint and auto-play
  interfaces, shared event types.

## 5. The engine (`core/lib/engine/`)

| Piece | Responsibility |
|-------|----------------|
| `Rng` | Our own PCG32. Test vectors freeze its raw output, `nextInt(n)` (rejection sampling) and the shuffle loop forever. Never `dart:math` `Random`: its output may change between SDK releases. |
| `Fnv32` | FNV-1a 32-bit for `Rules.hash`, masked to 32 bits after every step. Never `hashCode`/`Object.hash`: not stable between runs. |
| `Session` | Options, seed, deal, the start state, and per **move group** its moves and the state after it. One user action = one group (a move plus the auto-moves it triggers); undo drops the last group. `play(List<M> group)` applies the moves one by one and is all-or-nothing; it returns the state after each move (not stored), so the screen can animate the steps and work out each move's events. A `started` flag (set by the first move, kept by undo) drives the lifecycle. `Session` never computes auto-moves: each game has its own pure functions for that, and the app passes them in. |
| `SaveCodec` | Session ↔ small JSON. Loading replays every group through `Session.play` and checks the final hash. Never throws: anything off returns null. |
| `Clock` | Immutable play-time value. "Now" is monotonic milliseconds passed in by the app. |
| `Stats` | Counters per game and fixed stats key: played, won, drawn and the best time. "Played" and the result (won, drawn or lost) are recorded together when a game ends. `drawn` is written to the file only once there is a draw, so games that never draw keep their old file. |

## 6. Game lifecycle

| State | Meaning | Stats |
|-------|---------|-------|
| Fresh | Dealt (or an empty deal, for a game that deals on its first move, §4), not started | Not counted. "New game" re-deals. |
| Playing | Started, `outcome` is playing | Not recorded yet; the clock runs while on screen. |
| Won / Lost / Drawn | `outcome` says so | Played + result recorded; the save holds the finished game until the next deal is saved over it. |
| Abandoned | New game or Give up while Playing | Recorded as played + lost, after a confirmation. |

- Undo stays in the same game: undone back to its start, it keeps `started`. There is no redo
  and no restart (game sheet C12); a game that needs one asks for it in an `engine` issue.
- A won, lost or drawn game is final: no move or undo, so its result is never counted twice.
- A game whose stats key is null (chess between two players) is not counted at all: nothing is
  recorded when it ends or is abandoned, and the confirmation before leaving it doesn't say it
  will count as lost.
- Auto-moves are added only to a player's action: never on undo or load, and
  never before the first move.
- A save of a finished game is dropped on load without touching stats.
- A result (won, lost or abandoned) is recorded only after the save that ends the game has
  landed: the finished game's, or the new deal's for an abandoned one. So the save never goes
  back to a game the stats already counted. A kill between the two writes, or a failed save,
  loses that one result rather than counting it twice.

## 7. Saves and storage

Files live in the app's private folder (`AppStorage`, `lib/platform/storage.dart`):

| File | Contents |
|------|----------|
| `settings.json` | sound, look, default options per game, screen preferences per game (model: `lib/session/settings.dart`) |
| `stats.json` | counters per game and stats key |
| `saves/<gameId>.json` | the one current game of that type: in progress, or finished until the next deal |

Total well under 50 KB; nothing grows over time.

```json
{ "format": 1, "game": "klondike", "rules": 1, "options": {"draw": 3},
  "seed": 4711, "deal": [12, 40, 3, "...52 numbers..."], "started": true,
  "groups": [[1], [1540, 1156], [1508]], "hash": 2849174433, "elapsedMs": 84210 }
```

- **Deal + moves, not the board**, so undo works after a resume. Auto-moves are saved as real
  moves.
- **Verified on load:** every move must be legal and the final hash must match; otherwise the
  save is dropped quietly. A broken file counts as no file; the app never crashes on one.
- **Unreadable is not missing:** only a missing file or broken content (not UTF-8, not JSON)
  reads as no file. A file that is there but cannot be read (permissions, a failing disk)
  throws, so nothing is written over it: the game shows an error page with a way home, and
  settings and stats start from the defaults and stay in memory for that run.
- **Written** after every move group, when a game ends and when the app is hidden. Writes are
  atomic (`.tmp` + flush + rename) and run one at a time.
- **Where:** a platform channel `plainsimplegames/storage` returns Android's `filesDir` or iOS's
  Application Support folder. No storage plugin.
- **Never leaves the device:** Android backup and device transfer are off
  (`res/xml/data_extraction_rules.xml`); the iOS folder is excluded from backups.

## 8. The app (`lib/`)

- **Registry.** `lib/registry.dart` defines `GameEntry` and holds three lists: `games` (shipped),
  `debugGames` (shown only in debug builds, for games still being built) and `comingSoon`
  (cover-only `ComingSoonEntry`s with a title and a `CoverArt`, no rules or screen, shown after
  the others in every build as covers that open nothing). Adding a game = a
  folder in `core/lib/games/`, a folder in `lib/games/`, one line in `debugGames` (with explicit
  type arguments); when the game is done, that line moves to `games`. Games never import the registry. The registry holds `GameEntry` and the lists only, with no
  widgets beyond what `GameEntry` needs. `GameEntry<O, D, S, M>` keeps its typed fields private
  and exposes only non-generic members, because the list erases the type arguments (reading a
  typed field through it throws at runtime).
- **State.** `lib/session/` holds the `SessionController extends ChangeNotifier`: it wraps a
  `Session`, saves after every move group and follows the app lifecycle. A game screen listens
  only to it. A game against the computer gives its `GameEntry` an `Opponent`: whenever it is
  the computer's turn, the controller finds its move in an isolate it can stop (Undo, New game,
  leaving) and plays it as a group of its own, no sooner than the opponent's pace; Undo takes
  back to the player's turn with one save. That isolate and the deal of a game that deals on
  its first move (§4) share `IsolateJob`. The page shown when a game cannot be loaded (`load_failed_page.dart`) lives there
  too. No state-management package.
- **Settings** come in three kinds, all in `settings.json`. A game's **options** change its
  rules: they live in core `Rules`, count from the next deal and split the stats (Draw). A
  game's **screen preferences** change only how its screen lies: its own UI code reads them
  through a `PrefsCodec`, they apply at once and split nothing (Deck). **App-wide
  preferences** hold for every screen (Sound, Look). A new setting is an option only if it
  changes what a move means or what a game counts. The settings menu
  (`lib/session/settings_menu.dart`) shows the game's rows above the app-wide ones.
- **Screen frame.** Every game screen is built on the shared frame in `lib/session/`
  (`GameFrame`, the geometry; `GameScreen`, the widget): the insets, the upright top bar and
  bottom chips, the sideways rails, the board's box and the win card's place (docs/look.md
  §8.1). The frame builds and places Home, Settings, Statistics, the title and the win and
  waiting cards; the game gives its own chips, title and status, settings rows, stats blocks,
  its board, and a function that says whether its board lies sideways and how wide its rails
  are. Anything else of its own it places itself in the free space.
- **Layout.** Card games use a pure function `layout(state, size, theme)` that returns every
  card's position; it is unit-tested at several sizes and depends only on the size and the
  game's screen preferences, never on the orientation (Android ignores orientation locks on
  large screens). One widget per card, keyed by the card; after a
  move each card animates from its old to its new position.
- **Input.** Tap = the best legal move, drag = an explicit move. No double-tap handlers (they
  delay every single tap). Drags stay out of the system back-gesture zones.
- **Events.** Each game has a pure `events(before, move, after)` function in its own core folder.
  The app maps events to sound effects. No spoken announcements: the game never talks.
- **Animating a group.** `Session` commits a whole group at once (and it is saved at once). The
  screen then animates the step states that `play` returned one after another, e.g. auto-complete
  sends the cards to the foundations one by one. The animation runs only while it plays; nothing
  ticks when the board is idle.
- **Look.** [docs/look.md](look.md) is the spec for how every screen looks, moves and
  sounds; its tokens and shared painters live in `lib/retro/`.
- **Accessibility.** Every interactive element has a `Semantics` label from the ARB files.
  UI text follows the system text scale; card indices do not.
- **Grid games** draw the whole board with one `CustomPainter`, map taps to cells by arithmetic,
  and expose cells through `semanticsBuilder`.

## 9. Code rules

- **Rule of two.** Kits, shared widgets, optional interfaces and abstractions appear only when a
  second game needs the same thing. Until then the code lives inside the one game that uses it.
- **No new packages** without the maintainer's approval in an issue first; the shipped set and
  the direct dev dependencies are pinned in `tool/allowed_packages.txt` and
  `tool/allowed_dev_packages.txt`. **[checked]** No code generation except gen-l10n. A data
  table that a script in `tool/` makes offline (Klondike's winnable deals) is checked in like
  any source file; nothing is generated at build time.
- **Every UI string goes through the ARB files** (`lib/l10n/app_en.arb`), including card letters,
  which differ per language. Each key starts with its lane's prefix, has a description and is
  used. **[checked]** (string literals: heuristic)
- **Stable forever:** game ids, option keys, stats keys, move encodings, card numbering, the PRNG.
  Changing a meaning requires bumping `rulesVersion`; golden saves and PRNG test vectors catch
  accidental changes. **[checked]**
- **Painting.** Lay out text once per size and colour and cache it; reuse `Paint` and `Path`
  objects; `shouldRepaint` compares the state by identity *and* the theme colours.
- **CPU.** No `Ticker` or timer while idle; the clock display is the only periodic widget and
  ticks once per second only while the clock runs. Everyday animations (a move, a flip, a
  press) take ≤ ~200 ms each. The big moments are the exception: the deal (about 1 s) and the
  win (several seconds, skippable), as `docs/look.md` specifies. Animations run only after a
  player action, never while idle, and are off when the system asks for reduced motion. Heavy work (solvers) runs in `Isolate.run`,
  seeded.
- **Size.** Drawn in code first; approved PNG/WebP images only in `assets/images/` (no SVG: it
  needs a package); one bundled font (Nunito, Latin subset, about 90 KB); a few short WAV
  effects. Each game should add about 150 KB at most.
- **File size.** A file is as long as the one thing it does needs. Past **~400 lines**, check
  whether it still does one thing; often it does, and then it stays whole. Past **~600 lines**,
  the pull request must say why the file can't be split along a real seam, and the reviewer must
  agree. **800 lines** is the hard limit. A split follows a real seam: a part with its own name
  and job that can be read and tested on its own. "To stay under N lines" is never a reason to
  split, move or compress code; tests have no limit.
- **Hygiene [checked]:** source files have at most 800 lines; no `// ignore:` comments; no
  `debugPrint` or `dart:developer`; no skipped tests; TODO/FIXME/HACK comments name their issue as
  `TODO(#123): …`; no Markdown files beyond the documented ones; stricter lints (no catch without
  `on`, no discarded futures, only `Exception`s or `Error`s thrown (`only_throw_errors`)).

## 10. Tests

- `core` unit tests are the main safety net: rules per game, legality tables, edge cases.
- Every game has a **replay test** (play, save, load, same hash), a **no-mutation test**
  (`apply` leaves its input unchanged) and, from its first public release, **golden saves**
  that must keep loading. They live in `core/test/golden/<id>/`; `test/golden/` holds frozen
  `settings.json` and `stats.json` samples. Goldens are append-only: a new file may be added,
  an existing one is never edited, moved or deleted, and CI fails a pull request that does.
  Never regenerate one to get green. When a change to the format, deal or move encoding is
  intended, bump `rulesVersion`: the old goldens stay, their tests now expect a clean refusal
  (`decode` gives null) or a migration, and new goldens cover the new version.
- The app has `layout` tests at several sizes and widget tests for the shell flows.
- `test/repo_rules/` and `core/test/purity_test.dart` enforce the structure rules above;
  `tool/check.sh` runs everything. The iOS native code is compiled by the release workflow and on a Mac.
