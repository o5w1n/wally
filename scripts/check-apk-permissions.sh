#!/bin/bash
# Fails when an APK can reach the internet. Wally promises release builds never can.
# It also fails when the APK can't be read, so a missing tool never counts as a pass.
# Usage: bash scripts/check-apk-permissions.sh path/to/app-release.apk
set -euo pipefail

apk="${1:?usage: check-apk-permissions.sh <apk>}"
[ -f "$apk" ] || { echo "FAIL: no APK at $apk" >&2; exit 1; }

sdk="${ANDROID_HOME:-${ANDROID_SDK_ROOT:-}}"
[ -n "$sdk" ] || { echo "FAIL: set ANDROID_HOME to the Android SDK folder" >&2; exit 1; }

aapt2="$(find "$sdk/build-tools" -maxdepth 2 \( -name aapt2 -o -name aapt2.exe \) | sort -V | tail -n 1)"
[ -n "$aapt2" ] || { echo "FAIL: aapt2 not found under $sdk/build-tools" >&2; exit 1; }

permissions="$("$aapt2" dump permissions "$apk")"

# Wally always asks for READ_SMS, so its absence means the dump can't be trusted.
if ! grep -q "'android.permission.READ_SMS'" <<< "$permissions"; then
  echo "FAIL: could not read Wally's permissions from $apk" >&2
  exit 1
fi
if grep -q "'android.permission.INTERNET'" <<< "$permissions"; then
  echo "FAIL: $apk has the INTERNET permission" >&2
  exit 1
fi
echo "OK: no INTERNET permission in $apk"
