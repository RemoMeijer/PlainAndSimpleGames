# Instructions for AI agents

You are working on Plain & Simple Games, a small Flutter app with strict rules. Before you change
anything, read [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md) (what the code must look like) and
[docs/CONTRIBUTING.md](docs/CONTRIBUTING.md) (lanes, workflow, definition of done, what gets rejected).
Those files are the source of truth. This one covers what agents in particular get wrong.

## Scope

- Work on **one issue**. Touch only the files of its lane (docs/CONTRIBUTING.md, "Lanes"). If the work
  needs a file outside it, a new package, or a change to the engine contract: **stop and say so**
  in the issue or pull request. Don't work around it.
- Do what the issue asks, completely, and nothing more. If you notice something else worth
  fixing, mention it at the end of your report; don't fix it.
- Don't create files the issue didn't ask for: no summaries, notes, plans or scratch scripts.
  Explanations go in the pull request text.

## Before you write code

- Read the code you are about to change and the code it calls. Never assume an API, parameter or
  package exists: check it in this repo or in the pinned Flutter/Dart SDK.
- Working on a game? Its design sheet `docs/games/<id>.md` is the spec (card numbering, move
  encoding, options, input). Follow it; if it is unclear or wrong, ask.
- Painting, animating or adding sound to anything? [docs/look.md](docs/look.md) is the spec for
  colours, shapes, type, motion and sound. Use its tokens; don't invent new ones.
- Search for an existing helper before writing a new one.
- If the issue is ambiguous, ask instead of guessing.

## While you write code

- The checks in `tool/check.sh` encode most rules. When one fails, fix the code, never the check:
  don't loosen a lint, skip a test, add an exception to `test/repo_rules/`, or update golden
  files to get to green. If you believe a check is wrong, say so in the pull request.
- Don't chase a number. A file past ~400 lines is a prompt to check that it still does one
  thing, not an order to split it; past ~600 lines, explain in the pull request why it stays
  whole; 800 is the hard limit (docs/ARCHITECTURE.md §9). Never split, move or compress code just to
  get under a limit, and never say "to stay under N lines" as a reason.
- Write tests that fail without your change.
- Comments explain *why*. No narration of your change, no commented-out code.

## Before you hand in

Run `tool/check.sh` and fix what fails. Then report in the pull request (template provided):

- what changed and why, linked to the issue;
- which tests you added and what they prove;
- **what you did not verify** (e.g. not run on a device, not tested on iOS). Never claim
  something works that you didn't run.

## Git

- Work on your own branch (`<lane>/<issue>-<name>`), in your own worktree when several agents run
  at once. Commit only your own changes.
- Never push to `main`, never force-push a branch you didn't create, never rewrite history, never
  merge pull requests. The maintainer merges.
- Never commit secrets, keystores, `key.properties`, local paths or anything under `.claude/`.
- Never change `version:` in `pubspec.yaml`, create or move tags, or run `tool/release.sh`:
  releases are the maintainer's (docs/CONTRIBUTING.md, "Versions and releases"). `tool/check.sh`
  fails on a changed version, and the release script refuses to run under an agent.

## When you review

When your task is reviewing a pull request: follow the review checklist in docs/CONTRIBUTING.md,
report findings with file and line, and don't change the code yourself. Flag anything under
"Code that gets rejected", even when every check passes.
