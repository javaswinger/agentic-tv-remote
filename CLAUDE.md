# CLAUDE.md: context for Claude Code

Personal iPhone app (SwiftUI, iOS 17) that remote-controls Samsung Tizen TVs and DirecTV Gemini / Gemini Air boxes, mainly so we can **type and dictate from the phone**.
Read `README.md` → "How it talks to each device" before touching protocol code.

**Household specifics (TV models, network layout) are in `CLAUDE.local.md`**, which is git-ignored. Create it from `CLAUDE.local.example.md` if it's missing.
**Never commit IPs, model numbers, team IDs, `*.p12`, `Config/Local.xcconfig`, `Config/Rooms.plist` or `CLAUDE.local.md`.**

## What we tested before writing code

- Google TV app → Gemini box: pairing OK; keys OK; **text works in YouTube on the box**; text does **nothing** in DIRECTV's own search (custom keyboard); voice search works.
- SmartThings → Samsung: navigation and opening apps OK; no keyboard or mic offered.
- DIRECTV search keyboard: `a–m` / `n–z` (2×13), `123` on the left. Highlight starts on the **mic**; one Down → `a`. **Rewind = delete, Fast-forward = space.**
- ⚠️ Never enable Developer Options/ADB on a Gemini: DIRECTV says it permanently disables DIRECTV content.

## Design decisions

- Streaming apps run on the **DirecTV box** (typing works there). The Samsung handles menus, volume and power off.
- DIRECTV search = `DirecTVKeyboard` plans arrow and OK presses.
- Power On = Wake-on-LAN straight to the TV (unicast, no entitlement needed) plus waking the box; the box's HDMI-CEC is the fallback. App icons need the TV on the box's input: switching inputs from the app made DIRECTV take over unpredictably.
- Diagnose with the connection log (README → Connection log) before changing connection code.
- One bundled client certificate → all phones with the same build share the DirecTV pairing.
- The phone must be on the same network/subnet as the devices; the app connects by saved IP, not discovery.

## Working rules

- Build: `./scripts/setup.sh` (XcodeGen), then `xcodebuild -project TVRemote.xcodeproj -scheme TVRemote -destination 'generic/platform=iOS' build`.
- **Test before every install and check-in:** `./scripts/test.sh` (unit and integration tests in the Simulator, about a minute, with a coverage summary). All must pass. Fix a flaky test rather than rerunning it. New connection behavior confirmed on the real TV or box gets an integration test in `TVRemoteTests/` (stand-ins: `MockBox`, `MockTV`).
- Keep the README protocol section, `CHANGELOG.md` and README "Status and open questions" up to date with each change.
- **Journal:** at the end of every session, append an entry to `docs/JOURNAL.md` (date, what we tried, what failed, what changed, decisions). It's source material for an article about building this with Claude, so record failures and surprises honestly, not just wins. Keep it free of IPs and model numbers.
- **Prompts:** at the end of every session, also append that session's prompts to `docs/PROMPTS.md` (quoted as typed, private details in `[brackets]`), each with a one-line result. Same format as Phase 1.
- Before every commit, check that nothing private is staged: `git diff --cached | grep -nE '([0-9]{1,3}\.){3}[0-9]{1,3}'` should only show the example IPs in `Config/Rooms.example.plist`.
- Commit small, with clear messages.
