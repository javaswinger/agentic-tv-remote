# Build journal

Source material for an article on building this app with Claude agentic coding.
Newest entry at the bottom. Each entry: what we tried, what failed, what changed, and the decisions made.

## 2026-11-29: Phase 1, from the Claude mobile app (about 75 minutes)

**Tried**
- Described the app; Claude researched the Samsung WebSocket API and DIRECTV control options.
- Photos of the TV labels and the DirecTV device identified the hardware: the "USB controller" was actually a DirecTV Gemini Air (Android TV), with USB used only for power.
- Quick tests with existing apps: Google TV (DirecTV box) and SmartThings (Samsung).

**Failed or surprised us**
- Arrows in the Google TV app "didn't work". They did reach the box, but the TV was showing its own screen; OK woke the box and CEC switched the input.
- Typing into DIRECTV search from Google TV did nothing: DIRECTV draws its own keyboard.
- SmartThings offered no keyboard or mic for the Samsung.
- Devices were only discoverable on the mesh Wi-Fi: the mesh runs as a second router.

**Changed / decided**
- Use Google's Android TV remote protocol for the box (no ADB: DIRECTV warns it kills DIRECTV content).
- Run streaming apps on the box, where typing works.
- DIRECTV search: auto-type by planning arrow presses on its 2×13 keyboard (rewind deletes, fast-forward adds a space).
- Power On via waking the box and HDMI-CEC.

**Built**
- v0.1 SwiftUI app (~1,300 lines). Protocol messages decoded against the reference protobuf schemas; keyboard paths simulated.
- Made public-repo safe: personal settings in git-ignored config, certificate generated locally by `scripts/setup.sh`.
- README documents every device API.

**Next:** first Xcode build in Claude Code on the Mac; pair and test on real hardware.
