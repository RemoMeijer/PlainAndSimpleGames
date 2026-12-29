#!/usr/bin/env bash
# Makes a release; the only way a version changes (docs/CONTRIBUTING.md, "Versions and releases").
#
#   tool/release.sh first  "What's new"   the first release: 0.1.0+1 as pubspec.yaml has it
#   tool/release.sh patch  "What's new"   fixes only:         X.Y.Z+N -> X.Y.(Z+1)+(N+1)
#   tool/release.sh minor  "What's new"   a game or feature:  X.Y.Z+N -> X.(Y+1).0+(N+1)
#   tool/release.sh major  "What's new"   1.0.0, or players lose something: (X+1).0.0+(N+1)
#   tool/release.sh promote               the newest testing build goes to production
#
# A release: run every check, set the version, write the "What's new" files, build the Play
# bundle, commit "release: X.Y.Z+N", tag it play-X.Y.Z and copy the bundle to the release folder
# ($PSG_RELEASES, default ~/releases/plainsimplegames/X.Y.Z+N/). Promote tags the same commit
# vX.Y.Z, which F-Droid builds. Nothing is pushed or uploaded: the script prints those steps.
#
# Only a person at a terminal can release: the script refuses to run without one, in CI or under
# an AI agent, and asks for the new version to be typed before it changes anything.
set -euo pipefail
cd "$(dirname "$0")/.."

die() { printf 'release: %s\n' "$1" >&2; exit 1; }
releases=${PSG_RELEASES:-$HOME/releases/plainsimplegames}
changelogs=fastlane/metadata/android/en-US/changelogs

# --- Only a person, by hand ---------------------------------------------------------------------
[[ -z ${CI:-} ]] || die 'not in CI: releases are made by hand'
[[ -z ${CLAUDECODE:-} ]] || die 'not under an AI agent: releases are made by the maintainer'
[[ -t 0 && -t 1 ]] || die 'needs a terminal (run it yourself, not from a script or an agent)'

confirm() { # confirm <expected text>: the person types it, or nothing happens
  local typed
  printf '\nType %s to go on (anything else stops): ' "$1" >/dev/tty
  read -r typed </dev/tty
  [[ $typed == "$1" ]] || die 'stopped; nothing changed'
}

kind=${1:-}
notes=${2:-}
case $kind in first | patch | minor | major | promote) ;; *) sed -n '2,8p' "$0"; exit 2 ;; esac

[[ $(git branch --show-current) == main ]] || die 'releases are made from main'
[[ -z $(git status --porcelain) ]] || die 'uncommitted changes; commit or remove them first'

# Work happens on more than one computer: a release from a main that lacks GitHub's newest
# commits or tags would ship old code or reuse a version. Being ahead (unpushed work) is fine.
git fetch -q --tags origin main || die 'cannot reach GitHub (git fetch); a release needs it'
git merge-base --is-ancestor origin/main HEAD || die 'main is behind GitHub: git pull first'

# Release tags are signed like every commit (GitHub shows them as Verified).
[[ -n $(git config --get user.signingkey) ]] || die 'no signing key (git config user.signingkey)'

current=$(sed -n 's/^version: *//p' pubspec.yaml)
[[ $current =~ ^([0-9]+)\.([0-9]+)\.([0-9]+)\+([0-9]+)$ ]] || die "pubspec version '$current' is not X.Y.Z+N"
x=${BASH_REMATCH[1]} y=${BASH_REMATCH[2]} z=${BASH_REMATCH[3]} n=${BASH_REMATCH[4]}
latest=$(git describe --tags --abbrev=0 --match 'play-*' 2>/dev/null || true)

# --- Promote: the tested bundle goes to production, never rebuilt --------------------------------
if [[ $kind == promote ]]; then
  [[ -n $latest ]] || die 'no testing build yet (tool/release.sh first)'
  name=${latest#play-}
  [[ ${name%%.*} -ge 1 ]] || die "$name is a 0.y.z test version; production starts at 1.0.0 (tool/release.sh major)"
  git rev-parse -q --verify "refs/tags/v$name" >/dev/null && die "v$name exists already"
  printf 'Production release v%s: the bundle tested as %s, commit %s.\n' \
    "$name" "$latest" "$(git rev-list -n 1 "$latest" | cut -c1-12)"
  confirm "v$name"
  git tag -s "v$name" -m "v$name" "$latest^{commit}"
  folder=$(ls -d "$releases/$name+"* 2>/dev/null | head -1 || true)
  [[ -n $folder ]] && date -I >"$folder/promoted.txt"
  printf '\nTagged v%s. Next, by hand:\n' "$name"
  printf '  1. Play Console: promote release %s from testing to production.\n' "$name"
  printf '  2. git push origin v%s   (F-Droid builds this tag)\n' "$name"
  exit 0
fi

# --- A new build for testing --------------------------------------------------------------------
[[ -n $notes ]] || die 'give the "What'"'"'s new" text as the second argument'
[[ ${#notes} -le 500 ]] || die "\"What's new\" is ${#notes} characters; Play allows 500"
if [[ $kind == first ]]; then
  [[ -z $latest ]] || die "there is a release already ($latest); use patch, minor or major"
else
  [[ -n $latest ]] || die 'no release yet: the first one is tool/release.sh first'
  n=$((n + 1))
  case $kind in
    patch) z=$((z + 1)) ;;
    minor) y=$((y + 1)) z=0 ;;
    major) x=$((x + 1)) y=0 z=0 ;;
  esac
fi
name="$x.$y.$z"
version="$name+$n"
git rev-parse -q --verify "refs/tags/play-$name" >/dev/null && die "play-$name exists already"
[[ ! -e $releases/$version ]] || die "$releases/$version exists already"
[[ -f android/key.properties ]] || die 'android/key.properties is missing'

printf 'Testing release %s (was %s): Play versionCode %d, F-Droid %d and %d.\nWhat'"'"'s new: %s\n' \
  "$version" "$current" $((n * 10)) $((n * 10 + 1)) $((n * 10 + 2)) "$notes"
confirm "$version"

tool/check.sh || die 'checks failed; nothing changed'

# From here on files change: put them back if anything fails before the commit.
folder=$releases/$version
undo() {
  local failed=0
  # A failed commit leaves the bump staged, and a checkout from the index would keep it: unstage
  # first. Each path on its own, so one git knows nothing of does not stop the other.
  git reset -q -- pubspec.yaml "$changelogs" || failed=1
  git checkout -q HEAD -- pubspec.yaml || failed=1
  git checkout -q HEAD -- "$changelogs" 2>/dev/null || true
  git clean -fq -- "$changelogs" || failed=1
  rm -rf "$folder"
  return $failed
}
trap 'undo && die "failed; changes undone"; die "failed, and not everything was undone: see git status"' ERR
sed -i "s/^version: .*/version: $version/" pubspec.yaml
for code in $((n * 10)) $((n * 10 + 1)) $((n * 10 + 2)); do printf '%s\n' "$notes" >"$changelogs/$code.txt"; done
tool/build_play.sh
mkdir -p "$folder"
cp build/app/outputs/bundle/release/app-release.aab "$folder/"
printf '%s\n' "$notes" >"$folder/whats-new.txt"
(cd "$folder" && sha256sum app-release.aab >SHA256SUMS)
git add pubspec.yaml "$changelogs"
# The first release may change nothing (its version and notes are in already): tag HEAD then.
git diff --cached --quiet || git commit -q -m "release: $version"
trap - ERR

git rev-parse HEAD >"$folder/commit.txt"
git tag -s "play-$name" -m "$version" ||
  die "committed, but the tag failed: run  git tag -s play-$name -m $version  yourself"

printf '\nRelease %s is committed, tagged play-%s and saved in %s\nNext, by hand:\n' \
  "$version" "$name" "$folder"
printf '  1. git push origin main play-%s\n' "$name"
printf '  2. GitHub, Actions tab: wait until "Release builds" for play-%s is green\n' "$name"
printf '     (it checks the same commit for internet access and Google code, F-Droid'"'"'s scanner).\n'
printf '  3. Play Console: upload %s/app-release.aab to the testing track, notes from whats-new.txt.\n' \
  "$folder"
