#!/usr/bin/env bash
# Store screenshots from a running Android emulator, at the sizes Google Play wants, saved where
# the store files live (fastlane/metadata/android/en-US/images/, read by F-Droid and fastlane).
#
#   tool/screenshots.sh phone|seven|ten   the emulator takes that screen size; clean status bar
#   tool/screenshots.sh day|night         the system's light or dark mode (the app follows it)
#   tool/screenshots.sh shot <1-8>        saves the screen as <device folder>/<n>.png
#   tool/screenshots.sh reset             the emulator's own size, mode and status bar again
#
# In between, play the app to the position you want to show. Play needs 2 to 8 per device type,
# at most twice as long as wide: hence these sizes, not the 20:9 of most phones today.
set -euo pipefail
cd "$(dirname "$0")/.."

die() { printf 'screenshots: %s\n' "$1" >&2; exit 1; }
images=fastlane/metadata/android/en-US/images
state=build/screenshots-device # which size is set, so `shot` knows the folder

command -v adb >/dev/null || die 'adb not found (Android SDK platform-tools)'
[[ $(adb devices | grep -c 'device$') -eq 1 ]] || die 'needs exactly one running emulator or device'
sh() { adb shell "$@"; }
demo() { sh am broadcast -a com.android.systemui.demo -e command "$@" >/dev/null; }

case ${1:-} in
  phone | seven | ten)
    # Pixels and density: phone 9:16 at a common phone width (411 dp); tablets at the widths
    # Android calls 7" (600 dp) and 10" (800 dp).
    case $1 in
      phone) size=1080x1920 density=420 ;;
      seven) size=1200x1920 density=320 ;;
      ten) size=1600x2560 density=320 ;;
    esac
    sh wm size "$size"
    sh wm density "$density"
    # Demo mode: a full battery, full signal, no notifications and 12:00, so no screenshot shows
    # the emulator's own clutter.
    sh settings put global sysui_demo_allowed 1
    demo enter
    demo clock -e hhmm 1200
    demo battery -e level 100 -e plugged false
    demo network -e wifi show -e level 4 -e mobile hide
    demo notifications -e visible false
    mkdir -p build && printf '%s\n' "$1" >"$state"
    printf 'Screen is %s (%s). Restart the app if it was open, then play to a good spot.\n' "$1" "$size"
    ;;
  day) sh cmd uimode night no >/dev/null ;;
  night) sh cmd uimode night yes >/dev/null ;;
  shot)
    n=${2:-}
    [[ $n =~ ^[1-8]$ ]] || die 'give the screenshot number, 1 to 8'
    [[ -f $state ]] || die 'set a size first: tool/screenshots.sh phone|seven|ten'
    case $(cat "$state") in
      phone) folder=phoneScreenshots ;;
      seven) folder=sevenInchScreenshots ;;
      ten) folder=tenInchScreenshots ;;
    esac
    mkdir -p "$images/$folder"
    out=$images/$folder/$n.png
    adb exec-out screencap -p >"$out"
    # Play refuses a screenshot longer than twice its width; check before it gets that far.
    read -r w h < <(python3 -c 'import struct,sys; d=open(sys.argv[1],"rb").read(24); print(*struct.unpack(">II", d[16:24]))' "$out")
    (( w > 0 && h > 0 && (w > h ? w : h) <= 2 * (w < h ? w : h) )) || die "$out is ${w}x$h: wrong size"
    printf 'Saved %s (%sx%s)\n' "$out" "$w" "$h"
    ;;
  reset)
    sh wm size reset
    sh wm density reset
    sh cmd uimode night no >/dev/null
    demo exit
    rm -f "$state"
    ;;
  *) sed -n '2,10p' "$0"; exit 2 ;;
esac
