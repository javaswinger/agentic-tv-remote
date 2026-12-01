#!/usr/bin/env bash
# Build phase: records the git commit and build time in the built app's Info.plist.
# "+" means the build had changes that weren't committed.
set -euo pipefail
cd "$SRCROOT"
HASH=$(git rev-parse --short HEAD 2>/dev/null || echo unknown)
if [ "$HASH" != unknown ] && [ -n "$(git status --porcelain 2>/dev/null)" ]; then HASH="$HASH+"; fi
PLIST="$TARGET_BUILD_DIR/$INFOPLIST_PATH"
set_key() {
  /usr/libexec/PlistBuddy -c "Delete :$1" "$PLIST" 2>/dev/null || true
  /usr/libexec/PlistBuddy -c "Add :$1 string $2" "$PLIST"
}
set_key GitCommit "$HASH"
set_key BuildTime "$(date '+%b %-d, %-I:%M %p')"
