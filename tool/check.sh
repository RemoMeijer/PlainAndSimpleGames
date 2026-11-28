#!/usr/bin/env bash
# Hard-rule checks (PLAN §1.1, §11.3). Run from anywhere:
#
#   tool/check.sh            source checks only (fast, no build needed)
#   tool/check.sh --apk      also build the release APKs and inspect them
#
# Exits non-zero if any check fails.
set -uo pipefail
cd "$(dirname "$0")/.."

failures=0
pass() { printf '  ok    %s\n' "$1"; }
fail() { printf '  FAIL  %s\n' "$1"; failures=$((failures + 1)); }

echo "1. Packages that ship in the app (allowlist: tool/allowed_packages.txt)"
shipped=$(flutter pub deps --no-dev --style=list 2>/dev/null | sed -n 's/^- \([a-z0-9_]*\) .*/\1/p' | sort -u)
allowed=$(grep -v '^#' tool/allowed_packages.txt | sed '/^$/d' | sort -u)
extra=$(comm -23 <(echo "$shipped") <(echo "$allowed"))
if [ -z "$shipped" ]; then
  fail "could not list dependencies (run flutter pub get first)"
elif [ -n "$extra" ]; then
  fail "packages not on the allowlist: $(echo "$extra" | tr '\n' ' ')"
else
  pass "$(echo "$shipped" | wc -l) packages, all on the allowlist"
fi

echo "2. No Google libraries (R1)"
google='com\.google\.android\.gms|com\.google\.firebase|firebase|play-services|com\.google\.android\.play|play:core|admob|google_fonts'
if grep -nEi "$google" pubspec.yaml pubspec.lock core/pubspec.yaml android/build.gradle.kts \
     android/app/build.gradle.kts android/settings.gradle.kts; then
  fail "Google library reference found (see lines above)"
else
  pass "no Google libraries in pubspec or Gradle files"
fi

echo "3. No networking code (R3; this is the iOS guarantee)"
dart_net='dart:html|package:http/|package:web_socket|\bHttpClient\b|\bHttpServer\b|\bWebSocket\b|\b(Raw|Secure)?(Server)?Socket\b|\bInternetAddress\b|\bNetworkInterface\b|\bRawDatagramSocket\b'
native_net='URLSession|NSURLConnection|HttpURLConnection|java\.net\.|okhttp|Network\.framework|NWConnection'
if grep -rnE "$dart_net" lib core/lib --include='*.dart' ||
   grep -rnE "$native_net" android/app/src ios/Runner; then
  fail "networking code found (see lines above)"
else
  pass "no networking APIs in lib/, core/lib/, android/app/src/, ios/Runner/"
fi

echo "4. core/ stays pure (PLAN §9.1)"
if (cd core && dart test test/purity_test.dart >/dev/null 2>&1); then
  pass "core/lib imports only pure dart: libraries (core/test/purity_test.dart)"
else
  fail "core/lib uses Flutter, I/O, the wall clock or Random: run (cd core && dart test)"
fi

echo "5. Android release manifest has no INTERNET permission (R3)"
if grep -n 'android.permission.INTERNET' android/app/src/main/AndroidManifest.xml; then
  fail "INTERNET permission in the main manifest"
else
  pass "main manifest has no INTERNET permission"
fi

if [ "${1:-}" = "--apk" ]; then
  echo "6. Release APKs: permissions, 16 KB alignment, F-Droid scanner"
  flutter build apk --release --split-per-abi --target-platform android-arm,android-arm64 >/dev/null || fail "release build failed"
  sdk="${ANDROID_HOME:-${ANDROID_SDK_ROOT:-$HOME/Android/Sdk}}"
  aapt2=$(ls -d "$sdk"/build-tools/*/aapt2 2>/dev/null | sort -V | tail -1)
  if [ -z "$aapt2" ]; then
    fail "aapt2 not found under $sdk/build-tools"
  else
    for apk in build/app/outputs/flutter-apk/app-*-release.apk; do
      perms=$("$aapt2" dump permissions "$apk" 2>/dev/null)
      if echo "$perms" | grep -q 'android.permission.INTERNET'; then
        fail "$(basename "$apk") requests INTERNET (see build/app/outputs/logs/manifest-merger-release-report.txt)"
      else
        pass "$(basename "$apk"): no INTERNET permission"
      fi
    done
  fi
  zipalign=$(ls -d "$sdk"/build-tools/*/zipalign 2>/dev/null | sort -V | tail -1)
  if [ -n "$zipalign" ]; then
    for apk in build/app/outputs/flutter-apk/app-*-release.apk; do
      "$zipalign" -c -P 16 4 "$apk" >/dev/null 2>&1 && pass "$(basename "$apk"): 16 KB page aligned" \
        || fail "$(basename "$apk") is not 16 KB page aligned (Play requires it from Feb 2027)"
    done
  fi
  if command -v fdroid >/dev/null; then
    for apk in build/app/outputs/flutter-apk/app-*-release.apk; do
      fdroid scanner --exit-code "$apk" >/dev/null 2>&1 && pass "fdroid scanner: $(basename "$apk")" \
        || fail "fdroid scanner flagged $(basename "$apk")"
    done
  else
    echo "  skip  fdroid scanner (fdroidserver not installed)"
  fi
fi

echo
if [ "$failures" -eq 0 ]; then echo "All checks passed."; else echo "$failures check(s) failed."; fi
exit $((failures > 0))
