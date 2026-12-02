#!/usr/bin/env bash
# Runs the unit and integration tests in the iOS Simulator and prints a coverage summary.
# Nothing here reaches a real TV or box: the app shows "Running tests" and the integration
# tests use stand-ins on the Simulator itself. Usage: scripts/test.sh ["iPhone 17"]
set -uo pipefail
cd "$(dirname "$0")/.."

DEVICE="${1:-}"
if [ -z "$DEVICE" ]; then
  # First available iPhone simulator.
  DEVICE=$(xcrun simctl list devices available | sed -nE 's/^ +(iPhone[^(]*[^ (]) \([0-9A-F-]{36}\).*/\1/p' | head -1)
fi
if [ -z "$DEVICE" ]; then
  echo "No iPhone simulator found. Add one in Xcode (device menu > Manage Devices…)." >&2
  exit 1
fi

OUT=$(mktemp -d)
trap 'rm -rf "$OUT"' EXIT
echo "Testing on: $DEVICE"
xcodebuild test -project TVRemote.xcodeproj -scheme TVRemote \
  -destination "platform=iOS Simulator,name=$DEVICE" \
  -derivedDataPath "$OUT/dd" -enableCodeCoverage YES -resultBundlePath "$OUT/result.xcresult" \
  > "$OUT/log.txt" 2>&1
STATUS=$?

grep -E "recorded an issue|error:" "$OUT/log.txt" | sed 's/^/  /'
grep -E "Test run with" "$OUT/log.txt" | tail -1

if [ -d "$OUT/result.xcresult" ]; then
  echo
  echo "Coverage of the app (lines run by the tests):"
  # Target lines start at column 1, files are indented 4 spaces, functions 8.
  xcrun xccov view --report "$OUT/result.xcresult" 2>/dev/null \
    | awk '/^[^ ]/ {app = ($1 == "TVRemote.app")} app && /^    \/.*\.swift/ {n = split($1, p, "/"); printf "  %-26s %8s %s\n", p[n], $2, $3}' \
    | sort -k2 -n -r
  xcrun xccov view --report --only-targets "$OUT/result.xcresult" 2>/dev/null | awk '/TVRemote\.app/ {print "  Total:", $(NF-1), $NF}'
fi

if [ $STATUS -ne 0 ]; then
  echo
  echo "Tests FAILED. Full log kept at $OUT/log.txt"
  trap - EXIT
fi
exit $STATUS
