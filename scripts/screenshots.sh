#!/usr/bin/env bash
# Takes screenshots of the remote and Find it in the iOS Simulator and joins them into one
# image. No real TV or box is touched: the app runs with demo rooms that never resolve.
# Find it needs the TMDB and MDBList keys in Config/Local.xcconfig and an internet connection.
#
# Usage: scripts/screenshots.sh ["iPhone 18 Pro Max"] ["Breaking Bad"] [output folder]
# Output: the separate screens plus tv-remote-screens.png (joining them needs Pillow).
set -uo pipefail
cd "$(dirname "$0")/.."

DEVICE="${1:-iPhone 18 Pro Max}"
SEARCH="${2:-Breaking Bad}"
OUT="${3:-$HOME/Desktop/tv-remote-screens}"

ID=$(xcrun simctl list devices available | grep -F "    $DEVICE (" | head -1 | sed -nE 's/.*\(([0-9A-F-]{36})\).*/\1/p')
if [ -z "$ID" ]; then
  echo "No simulator named \"$DEVICE\". Add one in Xcode (device menu > Manage Devices…)." >&2
  exit 1
fi

mkdir -p "$OUT"
WORK=$(mktemp -d)
trap 'rm -rf "$WORK"; xcrun simctl status_bar "$ID" clear >/dev/null 2>&1' EXIT

echo "Simulator: $DEVICE. Search: $SEARCH. Saving to: $OUT"
xcrun simctl boot "$ID" 2>/dev/null
xcrun simctl bootstatus "$ID" >/dev/null
xcrun simctl ui "$ID" appearance light
xcrun simctl status_bar "$ID" override --time 9:41 --batteryState charged --batteryLevel 100 \
  --wifiBars 3 --cellularBars 4

# TEST_RUNNER_ variables reach the test with the prefix removed.
TEST_RUNNER_SCREENSHOT_DIR="$OUT" TEST_RUNNER_SCREENSHOT_SEARCH="$SEARCH" \
xcodebuild test -project TVRemote.xcodeproj -scheme Screenshots \
  -destination "id=$ID" -derivedDataPath "$WORK/dd" > "$WORK/log.txt" 2>&1
STATUS=$?
if [ $STATUS -ne 0 ]; then
  grep -E "error:|failed|recorded an issue" "$WORK/log.txt" | sed 's/^/  /' | head -20
  cp "$WORK/log.txt" "$OUT/screenshots-log.txt"
  echo "Screenshot test FAILED. Log: $OUT/screenshots-log.txt" >&2
  exit $STATUS
fi
ls "$OUT"/*.png

if python3 -c "import PIL" 2>/dev/null; then
  python3 scripts/compose_screens.py "$OUT" "$OUT/tv-remote-screens.png"
else
  echo "To join them into one image, install Pillow (python3 -m pip install --user pillow) and run:"
  echo "  python3 scripts/compose_screens.py \"$OUT\" \"$OUT/tv-remote-screens.png\""
fi
