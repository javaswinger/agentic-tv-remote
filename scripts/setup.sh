#!/usr/bin/env bash
# One-time local setup: creates git-ignored config, generates the client certificate,
# and generates the Xcode project. Safe to run again.
set -euo pipefail
cd "$(dirname "$0")/.."

CFG=Config/Local.xcconfig
ROOMS=Config/Rooms.plist
P12=TVRemote/Resources/client.p12

# 1. Local build settings
if [ ! -f "$CFG" ]; then
  PASS=$(openssl rand -hex 16)
  sed "s/^CLIENT_CERT_PASSWORD =.*/CLIENT_CERT_PASSWORD = $PASS/" Config/Local.xcconfig.example > "$CFG"
  echo "Created $CFG. Set DEVELOPMENT_TEAM (and APP_BUNDLE_ID) in it."
fi
PASS=$(grep '^CLIENT_CERT_PASSWORD' "$CFG" | sed 's/^CLIENT_CERT_PASSWORD *= *//')
if [ -z "$PASS" ]; then
  echo "CLIENT_CERT_PASSWORD is empty in $CFG" >&2
  exit 1
fi

# 2. Room defaults (optional)
if [ ! -f "$ROOMS" ]; then
  cp Config/Rooms.example.plist "$ROOMS"
  echo "Created $ROOMS. Put your TV and DirecTV IPs in it (or enter them in the app)."
fi

# 3. Client certificate the DirecTV box pairs with
if [ ! -f "$P12" ]; then
  mkdir -p "$(dirname "$P12")"
  TMP=$(mktemp -d)
  openssl req -x509 -newkey rsa:2048 -nodes -days 7300 \
    -keyout "$TMP/key.pem" -out "$TMP/cert.pem" -subj "/CN=atvremote/O=TVRemote" 2>/dev/null
  if openssl version | grep -q LibreSSL; then
    openssl pkcs12 -export -inkey "$TMP/key.pem" -in "$TMP/cert.pem" -out "$P12" -passout "pass:$PASS"
  else
    # OpenSSL 3: use algorithms iOS can import
    openssl pkcs12 -export -inkey "$TMP/key.pem" -in "$TMP/cert.pem" -out "$P12" -passout "pass:$PASS" \
      -certpbe PBE-SHA1-3DES -keypbe PBE-SHA1-3DES -macalg sha1
  fi
  rm -rf "$TMP"
  echo "Generated $P12"
fi

# 4. Streaming app icons (optional; needs the internet)
./scripts/fetch_app_icons.sh || true

# 5. Xcode project
if ! command -v xcodegen >/dev/null; then
  echo "Install XcodeGen first: brew install xcodegen" >&2
  exit 1
fi
xcodegen
echo "Done. Open TVRemote.xcodeproj"
