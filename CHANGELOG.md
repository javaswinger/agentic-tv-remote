# Changelog

## Unreleased

- `scripts/screenshots.sh`: a UI test takes the remote and Find it screens in the Simulator with demo rooms that never reach a real device, and `scripts/compose_screens.py` joins them into one image

## 1.1.0 (2026-12-03)

- On turns the TV on with Wake-on-LAN; the box is the fallback (sleep, then wake, if it's already awake)
- App icons turn everything on first if needed, wake the box from its screensaver (Wake, then Home), reopen the app if DIRECTV takes over, and do nothing if the app is already open. They need the TV on the DirecTV box's input
- Netflix and Hulu open without the playback error (Hulu's is closed with OK)
- Connection log in Settings, with Share and Clear Log
- Pairing screen: error text in dark red; instructions say "Start pairing" to match the button
- Error text is dark red; sheets use the system close button; Remove Room and Clear Log are full-width red buttons
- Unit and integration tests (37), run with `scripts/test.sh`, with a coverage summary. Integration tests use a stand-in box and TV on the Simulator; the app connects to nothing while tests run

## 1.0.0 (2026-12-01)

- Fixed a compile error in the hex-string parser used for pairing codes (`ClientIdentity.swift`)
- Teal color scheme in light and dark mode, matching the icon
- App icon (light, dark and tinted)
- A full-width menu picks the room and holds Settings; removing a room keeps a valid room selected
- A large control pinned below the room menu picks the active device (Samsung or DirecTV) and shows each one's connection state; Connect and Pair appear only when needed. Arrows and text follow the device
- On reconnects to the DirecTV box before waking it, then keeps trying to reach the TV; Off drops the TV connection
- Connection attempts have time limits (TV 6 s, box 8 s); after On the app waits about 90 s for the TV to start
- While the app is open and the box is connected, it quietly checks every 10 s whether the TV has come on (not for 3 minutes after Off, and only for a TV that already approved the phone)
- The app says when the iPhone isn't on Wi-Fi and reconnects when it returns; returning to the app no longer drops working connections
- Connection errors are in plain language, and an unpaired box says so
- DirecTV search: numbers work, and Send now opens a new, empty search from anywhere before typing. Spaces use the on-screen key; pressing another DirecTV button in the app stops the typing
- Find it: look up a movie or show for Rotten Tomatoes critics and audience scores (with counts and a color cue), Ebert's stars, and where it streams; tapping an app's icon opens it on the box. IMDb fills in when Rotten Tomatoes has nothing
- Send searches YouTube and Prime by link, with no keyboard; DirecTV search is the third choice. The old YouTube typing is gone
- Once a Samsung TV doesn't accept the phone, nothing automatic asks again until Connect or On is tapped
- Buttons (the apps' own icons, downloaded by `setup.sh` and not in git) open Netflix, Hulu, Prime, Apple TV and YouTube on the DirecTV box, and say so if an app doesn't open
- The app reconnects when the DirecTV box goes silent for about 15 seconds
- The version (git commit and build time) is at the bottom of the screen
- Removed the DirecTV search buttons (New Search, Delete, Space); Send does it all
- Text stays in the field after Send, with a small × to clear it
- Button labels stay on one line; Back, Home, Play/Pause and the channel buttons have visible labels, and Guide has a clearer icon
- After an approval request times out, the app says to tap Connect and then choose Allow
- README: running on simulators and taking screenshots (Xcode 27)
- README: what to do when iOS says the app isn't verified
- Added the missing `.gitignore` so private and generated files stay out of git

## 0.1 (2026-11-29)

First version.

- Rooms: Samsung TV + DirecTV box per room, editable in Settings or seeded from `Config/Rooms.plist`
- Samsung: WebSocket remote: navigation, volume, power off, text into Samsung keyboards
- DirecTV Gemini: Android TV remote protocol: pairing, keys, text into standard Android text fields
- DIRECTV search: auto-typing on the on-screen keyboard (letters and spaces)
- Power On wakes the DirecTV box (TV follows via HDMI-CEC); Off turns off the TV, then sleeps the box
- Personal settings kept in git-ignored files; `scripts/setup.sh` generates them and the client certificate
