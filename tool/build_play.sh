#!/usr/bin/env bash
# The App Bundle for Google Play, built the one way (docs/CONTRIBUTING.md, "Versions and releases").
#
#   tool/build_play.sh
#
# Reads `version: X.Y.Z+N` from pubspec.yaml, builds with versionCode N*10 and the flags of
# tool/release_flags.sh, and fails unless the bundle is signed with the upload key from
# android/key.properties (never the debug key). Anyone may run it to try a bundle; only a bundle
# that tool/release.sh built and archived is ever uploaded. Output:
#   build/app/outputs/bundle/release/app-release.aab
set -euo pipefail
cd "$(dirname "$0")/.."
source tool/release_flags.sh

die() { printf 'build_play: %s\n' "$1" >&2; exit 1; }

[[ -f android/key.properties ]] || die 'android/key.properties is missing (see docs/CONTRIBUTING.md)'

version=$(sed -n 's/^version: *//p' pubspec.yaml)
[[ $version =~ ^([0-9]+\.[0-9]+\.[0-9]+)\+([0-9]+)$ ]] || die "pubspec version '$version' is not X.Y.Z+N"
name=${BASH_REMATCH[1]}
code=$((BASH_REMATCH[2] * 10))

# keytool: on PATH, in JAVA_HOME, or the JDK Flutter itself uses (Android Studio's).
keytool=$(command -v keytool || true)
if [[ -z $keytool && -n ${JAVA_HOME:-} ]]; then keytool="$JAVA_HOME/bin/keytool"; fi
if [[ -z $keytool || ! -x $keytool ]]; then
  java=$(flutter doctor -v 2>/dev/null | sed -n 's/.*Java binary at: *//p' | head -1)
  keytool="$(dirname "$java")/keytool"
fi
[[ -x $keytool ]] || die 'keytool not found (set JAVA_HOME)'

rm -rf build/app/outputs/bundle build/symbols
flutter pub get --enforce-lockfile >/dev/null
flutter build appbundle "${RELEASE_FLAGS[@]}" --build-name="$name" --build-number="$code"

aab=build/app/outputs/bundle/release/app-release.aab
owner=$("$keytool" -printcert -jarfile "$aab" | sed -n 's/^Owner: //p' | head -1)
[[ -n $owner ]] || die 'the bundle is not signed'
[[ $owner != *'Android Debug'* ]] || die 'the bundle is signed with the debug key'

# The bundle's merged manifest (binary protobuf; its strings are stored as plain text) must not
# ask for the internet (docs/ARCHITECTURE.md R3): a package could add it without anyone noticing.
# The app ID must be found, or the manifest moved and this check would pass without looking.
manifest=$(unzip -p "$aab" base/manifest/AndroidManifest.xml | tr -c '[:print:]' '\n')
grep -q 'org\.plainsimplegames\.collection' <<<"$manifest" || die 'could not read the bundle manifest'
! grep -q 'android\.permission\.INTERNET' <<<"$manifest" || die 'the bundle asks for the INTERNET permission'

printf '\nPlay bundle %s (versionCode %d), signed by: %s\n%s\n' "$name" "$code" "$owner" "$aab"
