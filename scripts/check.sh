#!/bin/bash
# Wally's definition of done in one command. The pre-push hook, the Claude Stop check and CI all run it,
# so it must pass in Git Bash on Windows and on Ubuntu from a fresh clone. The APK build runs in CI only (slow).
set -euo pipefail
cd "$(dirname "$0")/.."

echo "== packages/wally_parser: analyze + test"
(cd packages/wally_parser && dart pub get > /dev/null && dart analyze --fatal-infos && dart test)

echo "== apps/mobile: analyze + test"
(cd apps/mobile && flutter pub get > /dev/null && flutter analyze && flutter test)

echo "check.sh: all checks passed"
