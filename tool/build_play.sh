#!/usr/bin/env bash
# The App Bundle for Google Play, built the one way (docs/CONTRIBUTING.md, "Versions and releases").
#
#   tool/build_play.sh
#
# Reads `version: X.Y.Z+N` from pubspec.yaml, builds with versionCode N*10 and the same flags as
# the checked release APKs, and refuses to finish unless the bundle is signed with the upload key
# from android/key.properties (never the debug key). Output:
#   build/app/outputs/bundle/release/app-release.aab
set -euo pipefail
cd "$(dirname "$0")/.."

die() { printf 'build_play: %s\n' "$1" >&2; exit 1; }

[[ -f android/key.properties ]] || die 'android/key.properties is missing (see docs/CONTRIBUTING.md)'

version=$(sed -n 's/^version: *//p' pubspec.yaml)
[[ $version =~ ^([0-9]+\.[0-9]+\.[0-9]+)\+([0-9]+)$ ]] || die "pubspec version '$version' is not X.Y.Z+N"
name=${BASH_REMATCH[1]}
build=${BASH_REMATCH[2]}
code=$((build * 10))

if [[ -n $(git status --porcelain) ]]; then
  printf 'build_play: warning: uncommitted changes; this bundle matches no commit\n' >&2
fi

# keytool: on PATH, in JAVA_HOME, or the JDK Flutter itself uses (Android Studio's).
keytool=$(command -v keytool || true)
if [[ -z $keytool && -n ${JAVA_HOME:-} ]]; then keytool="$JAVA_HOME/bin/keytool"; fi
if [[ -z $keytool || ! -x $keytool ]]; then
  java=$(flutter doctor -v 2>/dev/null | sed -n 's/.*Java binary at: *//p' | head -1)
  keytool="$(dirname "$java")/keytool"
fi
[[ -x $keytool ]] || die 'keytool not found (set JAVA_HOME)'

flutter pub get --enforce-lockfile >/dev/null
flutter build appbundle --release --build-name="$name" --build-number="$code" \
  --split-debug-info=build/symbols

aab=build/app/outputs/bundle/release/app-release.aab
owner=$("$keytool" -printcert -jarfile "$aab" | sed -n 's/^Owner: //p' | head -1)
[[ -n $owner ]] || die 'the bundle is not signed'
[[ $owner != *'Android Debug'* ]] || die 'the bundle is signed with the debug key'

printf '\nPlay bundle %s (versionCode %d), signed by: %s\n%s\n' "$name" "$code" "$owner" "$aab"
