# Contributing

How to work on Plain & Simple Games, for people and AI agents alike. What the code must look
like is in [docs/ARCHITECTURE.md](ARCHITECTURE.md); AI agents also follow [AGENTS.md](../AGENTS.md).

## Setup and checks

Install the Flutter version in [`flutter-version`](../flutter-version). Then, from the repo root:

```bash
flutter pub get        # app + core, one shared pubspec.lock
tool/check.sh          # every check: rules, formatting, analysis, all tests
```

`tool/check.sh` must pass before a pull request is opened. CI runs it again on every push and
pull request. Release builds (`tool/check.sh --apk`, which needs fdroidserver installed, plus an
unsigned iOS build) run only for version tags or when started by hand. Format with
`dart format lib test core`.

## Versions and releases

`version: X.Y.Z+N` in `pubspec.yaml` is the only place a version is written, and only
`tool/release.sh` changes it: `tool/check.sh` fails if the version differs from the newest
release tag's (`0.1.0+1` before the first release). The release script runs only by hand, for
the maintainer, at a terminal; it refuses CI and AI agents and asks for the version to be typed.

- **One version = one build.** Every build that leaves the maintainer's machine (any Google Play
  track, an F-Droid release, TestFlight) gets a new `X.Y.Z` *and* a new `N`. Neither is ever
  reused or lowered; local builds change nothing.
- **`N`, the build number,** goes up by exactly 1 per such build. It sets every store's code:
  Google Play's versionCode is `N*10`, F-Droid's are `N*10+1` (armeabi-v7a) and `N*10+2`
  (arm64-v8a), iOS's build number is `N`.
- **`X.Y.Z`:** `0.y.z` until the first production release, which is `1.0.0`. **Y** goes up for
  a new game or anything players will notice (a setting, a feature); **Z** for fixes and
  polish only (Y going up resets Z to 0). **X** goes up only if players lose something, such as
  saves that can't carry over; the aim is never.
- **A release** (`tool/release.sh first|patch|minor|major "What's new"`): all checks, the new
  version, "What's new" in `fastlane/metadata/android/en-US/changelogs/<versionCode>.txt` (for
  `N*10`, `N*10+1` and `N*10+2`, at most 500 characters), the Play bundle, a commit
  `release: X.Y.Z+N` tagged `play-X.Y.Z` (signed), and a copy of the bundle outside the repo. It
  runs only on a `main` that has everything GitHub has. The commit and tag are pushed first; once
  the "Release builds" run for the tag is green (F-Droid scanner, no INTERNET permission), the
  bundle goes to a Google Play testing track.
- **Production** (`tool/release.sh promote`): the tested bundle is promoted on Google Play, never
  rebuilt, and its commit gets `vX.Y.Z`. F-Droid builds those tags, and only those.
- **Building and signing:** `tool/build_play.sh` builds the bundle with
  [`tool/release_flags.sh`](../tool/release_flags.sh) and refuses one not signed with the upload
  key named in `android/key.properties` (git-ignored, never committed). Anyone may build to try
  something; only a bundle from `tool/release.sh` is uploaded.

## One change = one issue = one branch = one pull request

1. **Issue first.** Every change starts from an issue (or a numbered task in the maintainer's
   task list; `#N` works the same) that states the goal, the lane and the files
   it may touch (its *scope*), what "done" means, and what is out of scope. Use the *Task*
   template.
2. **Branch** from an up-to-date `main`: `<lane>/<issue>-<short-name>`, e.g.
   `klondike/12-auto-complete` or `engine/4-rng`.
3. **Commits** are small and say why: `klondike: group auto-moves with the player's move`.
4. **Pull request** with the template filled in. A pull request is one reviewable change. Past
   ~400 changed lines (tests and generated files not counted), it says why it can't be split
   along a real seam. Never split a pull request just for the number.
5. **CI must be green** and the branch up to date with `main`.
6. **Review** by someone other than the author (for AI agents: a separate reviewer session).
7. **The maintainer merges** with *squash and merge*, so `main` gets one commit per pull
   request. Nobody else pushes to `main`.

A game that isn't finished can still be merged: it sits in the registry's `debugGames` list,
which release builds don't show. So `main` never needs long-lived branches.

## Lanes: who touches what

Parallel work stays safe only when two changes never edit the same files. Each issue belongs to
one lane and, by default, stays inside it; each lane owns its code *and* its tests:

| Lane | Owns |
|------|------|
| `engine` | `core/lib/engine/`, `core/test/engine/` |
| `<game id>` (e.g. `klondike`) | `core/lib/games/<id>/`, `core/test/games/<id>/`, `lib/games/<id>/`, `test/games/<id>/`; its design sheet `docs/games/<id>.md` only with the maintainer's approval |
| `kits` | `core/lib/kits/`, `core/test/kits/`, `lib/kits/`, `test/kits/` |
| `session` | `lib/session/`, `test/session/`, `lib/registry.dart` (the `GameEntry` type) |
| `shell` | `lib/shell/`, `test/shell/`, `lib/app.dart` |
| `retro` | `lib/retro/`, `test/retro/`, `assets/images/`, `assets/sounds/` |
| `platform` | `lib/platform/`, `test/platform/`, `lib/main.dart`, `android/`, `ios/` |
| `tooling` | `tool/`, `.github/`, `test/repo_rules/`, `core/test/purity_test.dart`, the pubspecs, `pubspec.lock`, `analysis_options.yaml` files, `l10n.yaml`, `flutter-version`, `.gitattributes`, `.gitignore` |
| `docs` | `README.md`, `PRIVACY.md`, `docs/ARCHITECTURE.md`, `docs/CONTRIBUTING.md`, `AGENTS.md`, `CLAUDE.md`, `core/README.md`, `fastlane/`, `docs/look.md`, `docs/look/` |

The `tooling` and `docs` lanes, and the engine contract, are changed only by the maintainer or
with the maintainer's approval in the issue. Two issues whose scopes overlap are never worked on
at the same time. An issue's scope lists the files it may touch, and it may span lanes when the
maintainer approves it there; the table is the default.

Files every lane may touch, with the rule that keeps merges trivial:

- `lib/registry.dart`: a game lane adds its one line to `debugGames`, or moves it to `games`.
- `lib/l10n/app_en.arb`: add keys only in your lane's block, starting with your lane's name
  (`shellAppTitle`, `klondikeTitle`); every key needs an `@key` description and must be used.
  Regenerate with `flutter pub get` and commit the generated files.
- **The engine contract** (`core/lib/engine/`'s public API) changes only in an `engine` issue,
  never as a side effect of game work. If your issue needs a contract change, stop and ask in
  the issue.

## Definition of done

A change is done when:

- [ ] it does what the issue asks, and nothing the issue didn't ask for;
- [ ] `tool/check.sh` passes;
- [ ] new logic has tests that fail without the change;
- [ ] no new package, or it was approved in the issue and added to the allowlist;
- [ ] the pull request says honestly what was and wasn't verified (e.g. "not run on iOS").

A whole game is done when, in addition, it has a replay test, a no-mutation test and golden
saves; undo with auto-moves grouped; save and resume across an app kill; stats;
screen-reader labels everywhere; both themes, small and large screens, both orientations and
large text; and it has been played on an iPhone.

## Code that gets rejected

The usual ways a codebase turns into a mess. A reviewer rejects a pull request that:

- **goes outside its issue:** unrelated renames, reformatting, refactors, "while I was here"
  fixes (open a new issue instead);
- **adds speculative code:** abstractions, parameters, options or interfaces nothing uses yet
  (rule of two);
- **duplicates instead of reusing:** a second copy of an existing helper; search first;
- **hides problems:** loosened lints or checks, skipped or deleted tests, updated golden files
  without a stated reason, `try`/`catch` that swallows errors (expected failures, like a broken
  save file, are handled explicitly and tested);
- **chases a measurement:** code split, moved, squeezed or renamed only to satisfy a check or a
  number (file length, line count), instead of along a real seam (docs/ARCHITECTURE.md §9, "File
  size");
- **leaves noise:** commented-out code, comments that narrate the change ("added X", "new:"),
  placeholder implementations;
- **adds stray files:** summaries, notes, reports or scripts nobody asked for;
- **guesses:** APIs that don't exist, made-up versions, claims the author didn't verify.

The checks catch some of this automatically (see docs/ARCHITECTURE.md §9); review catches the rest.
Comments explain *why*, not *what*. Names are plain English.

## Review checklist

The reviewer (never the author) checks, in this order:

1. Scope: only the issue, only the lane's files.
2. The rules in [docs/ARCHITECTURE.md](ARCHITECTURE.md): layers, purity, determinism, rule of two.
3. Tests: do they test behaviour, and would they fail without the change?
4. Stability: did any id, key, encoding or move meaning change? Then `rulesVersion` must bump
   and the pull request must say so.
5. Size and CPU: no new assets; no timers, tickers or animations while idle.
6. Nothing from "Code that gets rejected".
7. File size: a file past ~400 lines still does one thing; one past ~600 lines has a reason in
   the pull request that holds up. Any split or move follows a real seam, not a number.

The reviewer reports findings with file and line; the author fixes them in the same pull
request.

## Licence of contributions

The project is licensed under GPL-3.0-or-later with the additional permission in
[`LICENSE-EXCEPTION`](../LICENSE-EXCEPTION), which allows distribution through app stores such as
Apple's App Store. By submitting a contribution you agree that it is licensed under the same
terms, including that permission, so every part of the app can ship on every platform.

## Decisions and questions

Design questions go into an issue *before* code is written. The maintainer decides; a decision
that changes a rule is written into docs/ARCHITECTURE.md (and, if checkable, into `test/repo_rules/`)
in the same pull request.
