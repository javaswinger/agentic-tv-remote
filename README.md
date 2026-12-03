# TV Remote

A personal iPhone remote for **Samsung Tizen TVs** and **DirecTV Gemini / Gemini Air** boxes (Android TV), with real text input:
type on the iPhone keyboard or dictate, and the text lands on the TV.

| Feature | How it works |
|---|---|
| Arrows / OK / Back / Home | Sent to the device highlighted in the segmented control at the top |
| Open Netflix, Hulu, Prime, Apple TV or YouTube on the DirecTV box | App links over the Android TV remote protocol. **The TV must be on the DirecTV box's input** |
| Find it: ratings, and where a movie or show streams | TMDB (titles, and services from JustWatch) and MDBList (scores), over the internet |
| Search YouTube or Prime on the DirecTV box | A search link, with no keyboard. Netflix, Apple TV and Hulu don't accept one |
| DirecTV's own search | Opens a new search and auto-types letters, numbers and spaces on DirecTV's on-screen keyboard |
| Text in Samsung's built-in apps | Samsung WebSocket API (only works if that app uses Samsung's system keyboard) |
| Volume / Mute | Samsung TV (falls back to the DirecTV box) |
| On / Off | On wakes the TV directly (Wake-on-LAN) and wakes the box; Off turns off the TV, then sleeps the box |

## How this was built

The whole app was built with Claude agentic coding. [`docs/PROMPTS.md`](docs/PROMPTS.md) has every prompt in order with what it produced; [`docs/JOURNAL.md`](docs/JOURNAL.md) records what was tried, what failed and what changed.

## Setup

Requirements: a Mac with Xcode 15+, an iPhone on iOS 17+, and [XcodeGen](https://github.com/yonaskolb/XcodeGen) (`brew install xcodegen`).

```bash
git clone <this repo>
cd TVRemote
./scripts/setup.sh
```

`setup.sh` creates your local, **git-ignored** files:

| File | What goes in it |
|---|---|
| `Config/Local.xcconfig` | `DEVELOPMENT_TEAM` (your Apple Team ID), `APP_BUNDLE_ID`, and a generated `CLIENT_CERT_PASSWORD` |
| `Config/Rooms.plist` | Optional room names and IPs (Samsung TV + DirecTV box per room) |
| `TVRemote/Resources/AppIcons/` | The streaming apps' icons, downloaded from the App Store listing (trademarks of their owners). Without them the buttons show names |
| `TVRemote/Resources/client.p12` | A client certificate + private key generated on your Mac. The DirecTV box pairs with it |

Edit `Config/Local.xcconfig` (and `Config/Rooms.plist` if you like), run `./scripts/setup.sh` again, open `TVRemote.xcodeproj`, and run it on your iPhone.
Rooms and IPs can also be entered or changed in the app's Settings.

> Nothing personal is committed. IPs, Team ID, the certificate and its password stay in the ignored files above.
> Samsung pairing tokens are stored on the phone only.

## First run

1. Your phone must be on the same network as the TVs.
2. **Samsung:** the first connection shows an "Allow?" prompt on the TV. Accept it, then tap Connect if it isn't connected yet.
   - The request **times out**, and the app then shows **Needs approval**. Be where you can see the TV, with its remote in hand, and tap **Connect** to ask again.
   - If no prompt appears, check the TV's device list (on the 2026 models: **Settings → All Settings → Connections → Device Connection Manager → Device List**) and allow **iPhone Remote**. Delete old or duplicate entries: three leftover ones there seemed to cause repeated prompts. Older models have an **Access Notification** setting (choose **First Time Only**); the 2026 models don't.
   - Each phone or simulator may need approval once per TV.
3. **DirecTV:** tap Pair, switch the TV to the DirecTV box, tap Start, and enter the 6-character code from the TV.
   Every phone running a build with the same `client.p12` shares that pairing.

### If the iPhone says the app isn't verified or trusted

With a free Apple account, iOS may ask you to trust or verify the developer again after a reinstall, and the app must be re-signed every 7 days. Xcode doesn't need to be open. The phone must be online.

1. Turn Wi-Fi off in **Settings** (Control Center may only disconnect it for a while). Turn Cellular Data on and any VPN off, and check that a web page loads.
2. Open **Settings → General → VPN & Device Management**, tap your Apple ID under **Developer App**, then tap **Verify** (or **Trust**). Go there directly rather than tapping the app.
3. Open TV Remote while still on cellular, then **turn Wi-Fi back on**; the remote needs it.
4. If that fails, restart the phone and repeat. Check that the date and time are automatic and iCloud Private Relay is off.
5. Last resort: delete the app and install it again. Rooms changed in the app and Samsung approvals on the phone are lost; the DirecTV pairing should survive because it follows the certificate.

A paid Apple Developer account with TestFlight avoids these steps.

Seen more than once. The first time, Verify failed three times on home Wi-Fi, then worked right away on cellular. Later, tapping the app and toggling Wi-Fi stopped helping, but the steps above worked. A Mac on the same network could reach Apple's server (`ppq.apple.com`), and the app's signature and profile were valid, so the problem was somewhere in the phone's Wi-Fi connection. The exact cause is unknown.

## Tests

```bash
./scripts/test.sh            # or: ./scripts/test.sh "iPhone 17"
```

Runs in the iOS Simulator in about a minute (about 20 s of tests, the rest is building) and prints a coverage summary. In Xcode: **Product > Test** (⌘U); coverage is under the Report navigator (⌘9) → the test run → **Coverage**.

**No real devices are touched.** While tests run, the app shows "Running tests" instead of connecting to your rooms, and the integration tests talk to stand-ins on the Simulator itself.

| Kind | Covers | Where |
|---|---|---|
| Unit | DIRECTV keyboard key plans (every 2-character combination, against a model of the keyboard), protobuf messages, app and search links, Find it scores and counts, room selection | `TVRemoteTests/*Tests.swift` |
| Integration, box | Connecting, reconnecting after silence, opening apps, "already open", Hulu's single OK, reopening after DIRECTV takes over, rejected links, the screensaver, On with the TV off, several taps while turning on | `BoxIntegrationTests` with `MockBox` |
| Integration, TV | Approval saved; no automatic retries after a timed-out or refused Allow, or two unexplained drops; Connect asks again | `SamsungIntegrationTests` with `MockTV` |

The stand-ins behave the way the real devices were seen to behave (in the connection log). They can't discover new behavior: only a real TV can. The box waits run 4× faster in tests (`AndroidTVRemote.timeScale`). The screens and the Find it lookups aren't covered.

## Simulators and screenshots

Use simulators to check the layout on other iPhones. These steps are for **Xcode 27**, where **Device Hub** replaces the Simulator app.

> **Before you run it**
> - If `Config/Rooms.plist` is filled in, the app connects to your **real TVs and boxes** through the Mac's network. Buttons work for real, and a TV may ask you to **Allow** the simulated phone.
> - **Settings shows your IP addresses.** Check every screenshot before sharing it.

### Put the app on a simulator

1. Open `TVRemote.xcodeproj` in Xcode. Make sure the scheme at the top is **TVRemote**.
2. Click the device name next to it and choose a simulator. If the model isn't listed, choose **Manage Devices…** at the bottom of that menu to add it, or create it from Terminal:
   ```bash
   xcrun simctl create "iPhone 15" "iPhone 15"
   ```
   If it still isn't listed, close and reopen the project.
3. Press **⌘R**. The app installs and opens in Device Hub.

The app stays on that simulator. Press **⌘R** again after code changes, and repeat for each model. Simulators don't need signing, a cable or Verify, and the app doesn't expire after 7 days.

Good sizes to check: iPhone SE (3rd generation) for small, iPhone 15 for medium, iPhone 18 Pro Max for large.

### Take screenshots

Run these in Terminal with **one** simulator running:

| For | Command |
|---|---|
| Clean status bar | `xcrun simctl status_bar booted override --time 9:41 --batteryState charged --batteryLevel 100 --wifiBars 3` |
| Normal status bar again | `xcrun simctl status_bar booted clear` |
| Dark mode | `xcrun simctl ui booted appearance dark` |
| Light mode | `xcrun simctl ui booted appearance light` |
| Save the screen to the Desktop | `xcrun simctl io booted screenshot ~/Desktop/iphone15.png` |

Use a new file name for each image. To include the phone frame, press **⇧⌘4**, then **Space**, and click the Device Hub window (this captures the whole window).

### Screenshots for articles (automated)

```bash
./scripts/screenshots.sh                     # or: ./scripts/screenshots.sh "iPhone 17" "Mad Men" ~/Desktop/shots
```

A UI test (`TVRemoteUITests/ScreenshotTests.swift`, in its own **Screenshots** scheme, not run by `test.sh`) opens the app on the simulator, saves the top and bottom of the remote, searches Find it and saves the results. `scripts/compose_screens.py` then joins the two halves of the remote where they overlap and puts them beside the results in `tv-remote-screens.png`. Default: iPhone 18 Pro Max, "Breaking Bad", `~/Desktop/tv-remote-screens/`.

- **No real devices are touched.** The app runs with `-screenshots`: two demo rooms whose addresses end in `.invalid` and never resolve, so both devices show as not connected and the app icons are dimmed. Your rooms on that simulator are left as they were, and the build label is hidden.
- Find it needs the keys in `Config/Local.xcconfig` and an internet connection.
- Joining the images needs Pillow (`python3 -m pip install --user pillow`); without it you get the separate screens.
- Even on the iPhone 18 Pro Max, the remote needs scrolling: the volume and channel rows are below the fold.

### What needs a real iPhone

Wi-Fi switching, the Local Network permission and dictation. Connect the iPhone to the Mac, turn on **Settings → Privacy & Security → Developer Mode**, and run the app from Xcode. With a free Apple account it expires after 7 days there too.

## Connection log

**Settings → Connection log** lists what happened with the TV and box connections, newest first: attempts, approvals (new, same or changed, never the value), drops with error codes, which app the box has in front, and every automatic step. It keeps the last 500 events on the phone, with no addresses or keys. **Share** sends it as text. With the iPhone connected to the Mac, it can be read from the app's data (`Library/Application Support/connection-log.txt`).

## Find it

Choose **Find it**, type or dictate a title, and tap Find. It needs two free keys in `Config/Local.xcconfig` (git-ignored), then `./scripts/setup.sh` and a new build:

| Key | From | For |
|---|---|---|
| `TMDB_KEY` | themoviedb.org (the short API key) | Titles, and the services that stream them in the US |
| `MDBLIST_KEY` | mdblist.com → Preferences → API Access | Scores. Without it, titles show no scores |

- **Critics** and **Audience** are Rotten Tomatoes scores, "–" when there's none. **Ebert** shows when his site rated it. **IMDb** shows only when both Rotten Tomatoes scores are missing. Each button opens that site's page (a Rotten Tomatoes search if the page isn't known).
- Dots: green is 75% and up (IMDb 7.5, Ebert 3), yellow 60% and up (IMDb 6, Ebert 2), red below that. These cutoffs are ours, not the sites'.
- Tapping an app's icon opens it on the box. YouTube and Prime also search for the title; for the others, the main screen shows the title to look for.
- Searches are sent to TMDB and MDBList. Each uses up to 8 MDBList requests; the free limit is reportedly 1,000 a day.
- The keys are inside the built app, so anyone with a copy could read them.
- Tried first: OMDb. It returned no Rotten Tomatoes scores for seven well-known titles. Rotten Tomatoes has no personal API keys that we could find.

Title data from [TMDB](https://www.themoviedb.org) and JustWatch, scores from [MDBList](https://mdblist.com). This product uses the TMDB API but is not endorsed or certified by TMDB.

## DirecTV search typing

- Choose **DirecTV**, type, and tap Send. The app leaves what you're watching, opens a new search and types it; it replaces any earlier search.
- The text stays in the field after Send. Fix it and Send again, or tap **×** to clear it.
- Other DirecTV buttons in the app stop the typing. Don't use the real remote while it types: the app can't see the screen.
- The search must open on the letters page. The app leaves it there after each search; if the real remote or an interrupted search left it on numbers, select `abc` once.
- If letters get skipped, slow down the typing speed in Settings.
- Letters, numbers and spaces only. DirecTV's keyboard has no symbols.
- Expect about 8 seconds for a short number and 22 for "apollo 13 movie" at the default speed.

## How it talks to each device

### 1. Samsung TVs: Tizen WebSocket remote API

Samsung's unofficial-but-stable local API, also used by the SmartThings app's remote. This API has been available on Samsung Tizen TVs since 2016.
Code: `TVRemote/Samsung/SamsungTV.swift`.

| | |
|---|---|
| Endpoint | `wss://<tv-ip>:8002/api/v2/channels/samsung.remote.control?name=<base64 app name>&token=<token>` |
| TLS | Self-signed certificate, which the app accepts for the TV's IP |
| Port 8001 | Same API without TLS on older models. Also `http://<tv-ip>:8001/api/v2/` returns device info JSON (handy test: open it in Safari). The app uses it to notice that the TV has come on; `device.PowerState`, where present, separates on from standby |
| Auth | First connection shows an **Allow / Deny** prompt on the TV. The TV then sends a token, which the app saves per TV and sends on every connect |
| Manage allowed devices | 2026 models: Settings → All Settings → Connections → Device Connection Manager → Device List |

Events received from the TV (JSON with an `event` field):

| Event | Meaning |
|---|---|
| `ms.channel.connect` | Connected. `data.token` holds the token to save |
| `ms.channel.unauthorized` | Denied on the TV |
| `ms.channel.timeOut` | Nobody answered the Allow prompt |
| `ms.remote.imeStart` / `ms.remote.imeEnd` | A Samsung on-screen keyboard opened or closed. Text can only be sent while it's open |

Key press:
```json
{"method":"ms.remote.control",
 "params":{"Cmd":"Click","DataOfCmd":"KEY_VOLUP","Option":"false","TypeOfRemote":"SendRemoteKey"}}
```
Keys used: `KEY_UP` `KEY_DOWN` `KEY_LEFT` `KEY_RIGHT` `KEY_ENTER` `KEY_RETURN` `KEY_HOME` `KEY_VOLUP` `KEY_VOLDOWN` `KEY_MUTE` `KEY_POWER`.

Text (only while a Samsung keyboard is open):
```json
{"method":"ms.remote.control",
 "params":{"Cmd":"<base64 UTF-8 text>","DataOfCmd":"base64","TypeOfRemote":"SendInputString"}}
{"method":"ms.remote.control","params":{"TypeOfRemote":"SendInputEnd"}}
```

Limits:
- **Power on:** a TV that's off still answers on the network (it refuses connections), and a Wake-on-LAN packet sent straight to its address turns it on: no broadcast, so no special Apple entitlement. The wired living room TV reported "standby" after 4 s and "on" after 10 s; accepting connections took up to 20 s. The MAC address comes from `device.wifiMac` in the info page and is kept on the phone. Untested on Wi-Fi (the bedroom TV).
- **Power on through the box** is the fallback: the box turns the TV on over HDMI-CEC only when it **wakes from sleep**. If the box is already awake, the app puts it to sleep for 4 s and wakes it. That worked when the box was awake and failed when it was asleep.
- **Switching inputs:** the TV's `KEY_HDMI2` did nothing; `KEY_HDMI` opens the input switcher, which settles on the box. But every switch makes the box bring up DIRECTV's live TV over HDMI-CEC, at times anywhere from right away to 6+ s later, so opening an app after it was unreliable. The app no longer switches inputs.
- **Apps with their own keyboards** (often Netflix and YouTube) never send `imeStart`, so text can't be sent to them this way. Use YouTube on the DirecTV box instead; Netflix on the box doesn't accept text either.

### 2. DirecTV Gemini / Gemini Air: Android TV Remote protocol v2

The Gemini and Gemini Air run Android TV, which includes Google's remote service, the same one the Google TV phone app uses.
Code: `TVRemote/AndroidTV/`.

> ⚠️ Don't enable **Developer options / ADB** on a Gemini. DIRECTV says it permanently disables DIRECTV content on the device. This protocol doesn't need it.

**Transport:** TLS using a client certificate (`client.p12`). Each message is a protobuf prefixed with its length as a varint. Schemas: `polo.proto` (pairing) and `remotemessage.proto` (remote), as published in androidtvremote2.

**Pairing (one time), port 6467**

| Step | App sends | Box replies |
|---|---|---|
| 1 | `pairing_request {service_name:"atvremote", client_name}` (field 10) | `pairing_request_ack` (11) |
| 2 | `options {input_encodings {type:HEXADECIMAL, symbol_length:6}, preferred_role:INPUT}` (20) | `options` (20) |
| 3 | `configuration {encoding {HEXADECIMAL, 6}, client_role:INPUT}` (30) | `configuration_ack` (31); a 6-character code appears on the TV |
| 4 | `secret {secret}` (40) | `secret_ack` (41), meaning paired |

Every pairing message also carries `protocol_version: 2` and `status: 200`. A wrong code comes back as status `402`.

The secret is `SHA-256(client modulus ‖ client exponent ‖ server modulus ‖ server exponent ‖ last 4 hex digits of the code)`. RSA values are big-endian bytes without leading zeros. The first byte of the hash must equal the first 2 hex digits of the code, which lets the app reject typos before sending.

**Remote session, port 6466** (same client certificate)

| Box sends | App replies |
|---|---|
| `remote_configure` (1) | `remote_configure {code1: 615, device_info {...}}`. 615 is the feature mask PING+KEY+IME+POWER+VOLUME+APP_LINK |
| `remote_set_active` (2) | `remote_set_active {active: 615}`; the remote is now live |
| `remote_ping_request` (8), every ~5 s | `remote_ping_response {val1}` (9). Missed pings drop the connection. If the box is silent for 15 s, the app reconnects |
| `remote_start {started}` (40) | none; `started` says whether the box is on |
| `remote_ime_key_inject` (20) | none; it names the app in front |

**Power On** always opens a new session first (one from before the box slept may be dead), then sends Wake (224). If the box reported it was off, the app follows with Power (26, only if it still says off) and Home, because a key press prompts CEC to turn on the TV.

Commands the app sends:
- **Key:** `remote_key_inject {key_code, direction: SHORT(3)}` (10)
- **Text (no longer used):** `remote_ime_batch_edit` (21) worked in YouTube, but a second send added to the first. Delete (67) erases characters there, but extra Deletes on an empty field appeared to act as Back. The box didn't report YouTube's text field, so apps that take text can't be detected that way. Netflix, Hulu and DIRECTV's own search ignored it; Netflix, Hulu and Apple TV also ignored letter keys (`KEYCODE_A`…).
- **Open an app:** `remote_app_link_launch_request {app_link}` (90). The box then reports the open app's package in `remote_ime_key_inject` (20 → 1 → 12). A link the box rejects returns `remote_error` (3) and drops the connection.

| App | Link | Package |
|---|---|---|
| Netflix | `https://www.netflix.com/title` | `com.netflix.ninja` |
| Hulu | `https://www.hulu.com/welcome`, then OK | `com.hulu.livingroomplus` |
| Prime | `https://app.primevideo.com` | `com.amazon.amazonvideo.livingroom` |
| Apple TV | `https://tv.apple.com` | `com.apple.atve.androidtv.appletv` |
| YouTube | `https://www.youtube.com` | `com.google.android.youtube.tv` |

Search links that work: `https://www.youtube.com/results?search_query=<words>` and `https://app.primevideo.com/search?phrase=<words>`. Apple TV dropped the words (`tv.apple.com/us/search?term=`, `tv.apple.com/search?q=`), and Hulu showed "There was an error playing this video" (`hulu.com/search?q=`).

Netflix and Hulu show "There was an error playing this video" for most links (Netflix's `nflx://…/search?q=` and Hulu's `/hub/home` included). `netflix.com/title` opens Netflix cleanly; every Hulu link shows the error, and OK closes it and leaves Hulu's home screen, so the app presses OK 5 s after Hulu appears. `market://launch?id=…` and `intent:` links are rejected. Opening an app that's already in front does nothing, since a second link brought Hulu's error back and its OK then selected something.

When the TV switches inputs or turns on, the box brings DIRECTV (`com.att.tv.openvideo`) to the front, sometimes showing only its pop-up (`com.android.systemui`). For 25 s after opening an app, the app reopens it if that happens (twice at most). From the screensaver (`com.glance.tv.directv`), on its way to sleep, the box ignores app links; Wake alone didn't help, Wake then Home did.

Netflix opens from several links but ignores the title or search words in them. Didn't work: `https://www.hulu.com`, `hulu://`, `https://www.netflix.com/search?q=`. The Search key (84) opens Google's voice prompt, which takes no text.

Android key codes used:

| Key | Code | Key | Code |
|---|---|---|---|
| Home | 3 | Volume up / down | 24 / 25 |
| Back | 4 | Play/Pause | 85 |
| D-pad up / down / left / right | 19 / 20 / 21 / 22 | Rewind / Fast-forward | 89 / 90 |
| D-pad center (OK) | 23 | Mute | 164 |
| Channel up / down | 166 / 167 | Guide | 172 |
| Sleep / Wake up | 223 / 224 | Power (toggle) | 26 |

### 3. DIRECTV search: auto-typing on the on-screen keyboard

DIRECTV's own app draws its own keyboard and ignores Android text input, so the app types the way you would with the remote, just faster.
Code: `TVRemote/DirecTV/DirecTVKeyboard.swift`.

```
[123] a b c d e f g h i j k l m [⌫]   ⌫ = Rewind (89)
      n o p q r s t u v w x y z [␣]   ␣ = Fast-forward (90)
```
- Opening a search: **Home, Left, Up, OK**, with pauses (2.0, 1.0, 0.6 and 2.5 s) for each screen. The search opens empty, with the highlight on the mic; one **Down** lands on `a`. DirecTV remembers which page was showing.
- For each letter, the app works out the Up/Down and Left/Right moves from its current position, then presses OK.
- `[123]` switches to the numbers page and becomes `[abc]`, still highlighted:

```
[abc] 1 2 3 4 5 [⌫]
      6 7 8 9 0 [␣]
```
- After `[abc]`, the highlight wasn't where the app expected, so it presses **Right** until it stops at ⌫ and counts back from there.
- **Left** from `n` or `6` opens DirecTV's side menu, so `[123]` and `[abc]` are reached only along the top row.
- Spaces use the on-screen ␣ key. Fast-forward stopped adding them in one test, possibly because it went to a program playing in the background.
- Presses are spaced by a configurable delay (default 0.12 s). "yellowstone" takes about 74 presses.

## Project layout

- `TVRemote/Samsung/SamsungTV.swift`: Samsung WebSocket remote (`wss://TV:8002`)
- `TVRemote/AndroidTV/`: Android TV remote protocol: pairing (port 6467), remote (port 6466), small protobuf encoder
- `TVRemote/DirecTV/DirecTVKeyboard.swift`: plans key presses for DirecTV's on-screen keyboard
- `TVRemote/Find/`: title lookup (TMDB and MDBList)
- `TVRemote/Views/`: SwiftUI screens
- `scripts/test.sh`: runs the tests with a coverage summary
- `TVRemoteTests/`: unit and integration tests, with the stand-in box and TV
- `scripts/screenshots.sh`, `scripts/compose_screens.py`, `TVRemoteUITests/`: screenshots for articles (Screenshots scheme)
- `scripts/stamp_version.sh`: puts the git commit and build time in the app (`+` = uncommitted changes)
- `project.yml`: XcodeGen project definition

## Status and open questions

See [CHANGELOG.md](CHANGELOG.md) for what changed in each version.

- [x] First signed build on an iPhone
- [x] Samsung: text works on recent (2026) models in the apps tried (reported by the user; an earlier attempt failed for an unknown reason)
- [x] DirecTV box: pairing and text in YouTube on the box from this app
- [x] DIRECTV search: typing works at the default press delay
- [x] Power: Off and On work in both rooms (reported by the user)
- [x] App buttons open all five apps on the box (reported by the user)
- [x] App buttons with the box asleep or on its screensaver, and with the TV off (On first) (reported by the user)
- [ ] App buttons when the TV is on another input: not supported; switch the TV to the box first
- [ ] Wake-on-LAN on a TV on Wi-Fi (bedroom)
- [x] Find it: lookups checked in the simulator
- [x] Find it on the phone: opening apps from results, rating pages, dictation, a foreign title (reported by the user)
- [x] Search links: YouTube and Prime work; Netflix, Apple TV and Hulu don't (reported by the user)
- [x] YouTube and Prime search from the phone, including spaces and corrected text (reported by the user)
- [x] Repeat Allow prompts: stopped after deleting three old entries from the TV's device list
- [ ] Play/Pause: which apps on the box respond to it? (It doesn't control apps running on the Samsung)
- [x] Digits in DIRECTV search, with Send opening the search itself (reported by the user)
- [ ] DIRECTV search: shorten the typing time; detect a search left on the numbers page

## Credits

Protocol details were cross-checked against [androidtvremote2](https://github.com/tronikos/androidtvremote2) and [samsungtvws](https://github.com/xchwarze/samsung-tv-ws-api).

Not affiliated with Samsung, DIRECTV or Google.
