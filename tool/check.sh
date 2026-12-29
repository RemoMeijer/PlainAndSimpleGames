#!/usr/bin/env bash
# Every check a change must pass (docs/CONTRIBUTING.md). CI runs exactly this script.
#
#   tool/check.sh          hard rules, formatting, analysis and all tests
#   tool/check.sh --apk    the same, plus release APKs that get inspected
#
# Exits non-zero if anything fails.
set -uo pipefail
cd "$(dirname "$0")/.."

failures=0
pass() { printf '  ok    %s\n' "$1"; }
fail() { printf '  FAIL  %s\n' "$1"; failures=$((failures + 1)); }

# run <description> <command...>: one line on success, the command's output on failure.
run() {
  local what="$1" out
  shift
  if out=$("$@" 2>&1); then
    pass "$what"
  else
    fail "$what"
    printf '%s\n' "$out" | tail -40 | sed 's/^/        /'
  fi
}

# allowlist <description> <allowlist file> <names, one per line>
allowlist() {
  local what="$1" file="$2" names="$3" allowed extra
  allowed=$(grep -v '^#' "$file" | sed '/^$/d' | sort -u)
  extra=$(comm -23 <(echo "$names" | sort -u) <(echo "$allowed"))
  if [ -z "$names" ]; then
    fail "$what: nothing found (run flutter pub get first)"
  elif [ -n "$extra" ]; then
    fail "$what: not on $file: $(echo "$extra" | tr '\n' ' ')"
  else
    pass "$what: $(echo "$names" | wc -l) packages, all on $file"
  fi
}

echo "1. Packages (docs/ARCHITECTURE.md §9)"
shipped=$(flutter pub deps --no-dev --style=list 2>/dev/null | sed -n 's/^- \([a-z0-9_]*\) .*/\1/p' | sort -u)
allowlist "shipped packages" tool/allowed_packages.txt "$shipped"
dev=$(awk '/^dev_dependencies:/ { on = 1; next } /^[^ #]/ { on = 0 }
           on && /^  [a-z0-9_]+:/ { sub(/:.*/, ""); gsub(/ /, ""); print }' pubspec.yaml core/pubspec.yaml)
allowlist "direct dev dependencies" tool/allowed_dev_packages.txt "$dev"

echo "2. No Google libraries (R1)"
google='com\.google\.android\.gms|com\.google\.firebase|firebase|play-services|com\.google\.android\.play|play:core|admob|google_fonts'
if grep -nEi "$google" pubspec.yaml pubspec.lock core/pubspec.yaml android/build.gradle.kts \
     android/app/build.gradle.kts android/settings.gradle.kts; then
  fail "Google library reference found (see lines above)"
else
  pass "no Google libraries in pubspec or Gradle files"
fi

echo "3. No networking code (R3; on iOS this is the only guarantee)"
dart_net='dart:html|package:http/|package:web_socket|\bHttpClient\b|\bHttpServer\b|\bWebSocket\b|\b(Raw)?(Secure)?(Server)?Socket\b|\bInternetAddress\b|\bNetworkInterface\b|\bRawDatagramSocket\b'
# Flutter's own ways to fetch over the network, which need none of the names above.
dart_net+='|\bImage\.network\b|\bNetworkImage\b|\bNetworkAssetBundle\b|\bFadeInImage\.[a-zA-Z]*[Nn]etwork'
native_net='URLSession|NSURLConnection|HttpURLConnection|java\.net\.|okhttp|Network\.framework|NWConnection'
if grep -rnE "$dart_net" lib core/lib --include='*.dart' 2>/dev/null ||
   grep -rnE "$native_net" android/app/src ios/Runner; then
  fail "networking code found (see lines above)"
else
  pass "no networking APIs in lib/, core/lib/, android/app/src/, ios/Runner/"
fi

echo "4. Android manifest (R3)"
if grep -n 'android.permission.INTERNET' android/app/src/main/AndroidManifest.xml; then
  fail "INTERNET permission in the main manifest"
else
  pass "main manifest has no INTERNET permission"
fi

echo "5. Version (only tool/release.sh changes it)"
# pubspec.yaml must hold the version of the newest release tag behind HEAD (0.1.0+1 before the
# first release), so no branch, script or agent can bump, lower or reuse a build number.
version=$(sed -n 's/^version: *//p' pubspec.yaml)
tag=$(git describe --tags --abbrev=0 --match 'play-*' 2>/dev/null || true)
expected=0.1.0+1
if [ -n "$tag" ]; then expected=$(git show "$tag:pubspec.yaml" | sed -n 's/^version: *//p'); fi
if [ "$version" = "$expected" ]; then
  pass "pubspec version $version is the ${tag:-pre-release} version"
else
  fail "pubspec version is $version, but ${tag:-no release yet} says $expected: only tool/release.sh changes it"
fi

echo "6. Formatting, analysis, tests"
run "dart format (lib, test, core)" dart format --output=none --set-exit-if-changed lib test core
run "flutter analyze" flutter analyze
run "flutter test (app, including the repo rules)" flutter test
run "dart test (core, including purity)" bash -c 'cd core && dart test'

if [ "${1:-}" = "--apk" ]; then
  echo "7. Release APKs: permissions, 16 KB alignment, F-Droid scanner"
  source tool/release_flags.sh
  run "release build (armeabi-v7a, arm64-v8a)" \
    flutter build apk "${RELEASE_FLAGS[@]}" --split-per-abi --target-platform android-arm,android-arm64
  sdk="${ANDROID_HOME:-${ANDROID_SDK_ROOT:-$HOME/Android/Sdk}}"
  aapt2=$(ls -d "$sdk"/build-tools/*/aapt2 2>/dev/null | sort -V | tail -1)
  zipalign=$(ls -d "$sdk"/build-tools/*/zipalign 2>/dev/null | sort -V | tail -1)
  for apk in build/app/outputs/flutter-apk/app-*-release.apk; do
    name=$(basename "$apk")
    if [ -z "$aapt2" ]; then
      fail "aapt2 not found under $sdk/build-tools"
    # A dump that failed or names no package has no permissions to find either: not a pass.
    elif ! dump=$("$aapt2" dump permissions "$apk" 2>&1) ||
         ! grep -qF 'package: org.plainsimplegames.collection' <<<"$dump"; then
      fail "$name: aapt2 could not read its permissions: $dump"
    elif grep -q 'android.permission.INTERNET' <<<"$dump"; then
      fail "$name requests INTERNET (see build/app/outputs/logs/manifest-merger-release-report.txt)"
    else
      pass "$name: no INTERNET permission"
    fi
    if [ -z "$zipalign" ]; then
      fail "zipalign not found under $sdk/build-tools"
    elif "$zipalign" -c -P 16 4 "$apk" >/dev/null 2>&1; then
      pass "$name: 16 KB page aligned"
    else
      fail "$name is not 16 KB page aligned (Play requires it from Feb 2027)"
    fi
    if command -v fdroid >/dev/null; then
      run "fdroid scanner: $name" fdroid scanner --exit-code "$apk"
    else
      fail "fdroid scanner: $name (fdroidserver not installed; pipx install fdroidserver)"
    fi
  done
fi

echo
if [ "$failures" -eq 0 ]; then echo "All checks passed."; else echo "$failures check(s) failed."; fi
exit $((failures > 0))
