#!/usr/bin/env bash
# Downloads the streaming apps' icons from Apple's public App Store listing, for personal use.
# They're trademarks of their owners, so they're git-ignored. Without them the app shows names.
set -euo pipefail
cd "$(dirname "$0")/.."
DIR=TVRemote/Resources/AppIcons
mkdir -p "$DIR"
for PAIR in netflix:363590051 hulu:376510438 prime:545519333 appletv:1174078549 youtube:544007664; do
  NAME=${PAIR%%:*}; ID=${PAIR##*:}; OUT="$DIR/icon-$NAME.jpg"
  [ -f "$OUT" ] && continue
  URL=$(curl -fsS -m 15 "https://itunes.apple.com/lookup?id=$ID&country=us" \
    | grep -oE '"artworkUrl512" *: *"https://[^"]*\.mzstatic\.com/[^"]+"' | head -1 | sed -E 's/.*"(https[^"]+)"/\1/' || true)
  if [ -n "$URL" ] && curl -fsS -m 20 "$URL" -o "$OUT.tmp" && sips -s format jpeg -Z 240 "$OUT.tmp" --out "$OUT" >/dev/null 2>&1; then
    echo "Downloaded the $NAME icon"
  else
    echo "Couldn't download the $NAME icon; the app will show its name" >&2
  fi
  rm -f "$OUT.tmp"
done
