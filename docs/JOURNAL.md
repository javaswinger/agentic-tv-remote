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

## 2026-11-30: First build attempt, in Claude Code on the Mac

**Tried**
- Read the docs and checked the toolchain for the build (`setup.sh` and `xcodebuild` were not run: their tools were missing).

**Failed or surprised us**
- The build couldn't run: only the Command Line Tools were installed, with no Xcode (so no iOS SDK) and no XcodeGen.
- Files meant to be git-ignored (local config, certificate, household notes) were tracked and had been pushed to the public repo. There was no `.gitignore`, although the docs assumed one. Claude stopped short of rewriting public history without approval.
- Type-checking against the Mac SDK found one real error: inside `extension Array where Element == UInt8`, a bare `Array(hex)` means `Array<UInt8>`.
- That type-check alone wasn't enough. Full compilation then failed on `@State`, a macro in this SDK whose plugin ships only with Xcode.

**Changed / decided**
- Fixed the error with `[Character](hex)`.
- Compiled all sources for Mac Catalyst using temporary copies with a stand-in for `@State`: no errors or warnings. This is not an iOS build: signing, the XcodeGen project, resources and runtime behavior are untested.

- Privacy cleanup: made the GitHub repo private, then the repo was deleted. Added the missing `.gitignore`, rebuilt the local history without the private files, purged the old commit, and generated a new certificate and password. Copies made while the repo was public can't be ruled out.
- A command Claude suggested failed because it wrapped onto two lines when pasted; Claude reran it on one line.

**Next:** create a new private GitHub repo and push the clean history; install Xcode and XcodeGen; run the real build.
