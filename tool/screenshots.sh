#!/usr/bin/env bash
# Store screenshots, drawn by the app itself in a widget test: no emulator, no status bar,
# navigation bar or notifications, and the same pictures on every run.
#
#   tool/screenshots.sh
#
# Writes fastlane/metadata/android/en-US/images/phoneScreenshots/1.png … (read by F-Droid and
# fastlane). The shots, their order and the game positions are in tool/store_screenshots_test.dart.
# Look at them before committing: the host draws with Skia, a phone with Impeller.
set -euo pipefail
cd "$(dirname "$0")/.."

flutter test tool/store_screenshots_test.dart
ls -1 fastlane/metadata/android/en-US/images/phoneScreenshots
