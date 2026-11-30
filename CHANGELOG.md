# Changelog

## Unreleased

- Fixed a compile error in the hex-string parser used for pairing codes (`ClientIdentity.swift`)
- Added the missing `.gitignore` so private and generated files stay out of git

## 0.1 (2026-11-29)

First version.

- Rooms: Samsung TV + DirecTV box per room, editable in Settings or seeded from `Config/Rooms.plist`
- Samsung: WebSocket remote: navigation, volume, power off, text into Samsung keyboards
- DirecTV Gemini: Android TV remote protocol: pairing, keys, text into standard Android text fields
- DIRECTV search: auto-typing on the on-screen keyboard (letters and spaces)
- Power On wakes the DirecTV box (TV follows via HDMI-CEC); Off turns off the TV, then sleeps the box
- Personal settings kept in git-ignored files; `scripts/setup.sh` generates them and the client certificate
