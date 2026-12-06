# Sourced by tool/check.sh and tool/build_play.sh: the flags of every Android release build, so the
# checked APKs and the published bundle are built the same way.
#
# --obfuscate shortens Dart names (arm64 libapp.so 131 KB smaller, measured 2026-12-06); it needs
# --split-debug-info, which moves the Dart debug info out of the app (700 KB smaller). Both only
# matter for reading a stack trace, and the app reports none: build/symbols is not kept.
# shellcheck disable=SC2034  # used by the scripts that source this file
RELEASE_FLAGS=(--release --obfuscate --split-debug-info=build/symbols)
