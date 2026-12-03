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

- Switched all commits to a GitHub noreply address and pushed the clean history to a new private repo.
- With Xcode and XcodeGen installed, the unsigned iOS build succeeded with no further code changes. The documented (signed) build failed only because no development team is set.

- First run on a real iPhone. Xcode said the app was running, but the phone didn't list it; installing from the command line worked. Cause unknown.
- "TV off or unreachable" was really the bundled example IPs. "Couldn't connect. Pair it, or check the IP" just meant not paired. Vague messages cost several rounds.
- Worked on hardware: Samsung connection, DirecTV pairing and arrows, YouTube text, DIRECTV search typing, dictation, Off.
- Didn't work: Samsung text (cause unknown); On after Off. With everything off, the TV was off the network but the box still answered.
- Added the segmented device control, reworked On and Off, and made the errors specific.
- The phone kept switching between two Wi-Fi networks, and only one reached the devices. Claude had advised against Access Point mode earlier because it changes every IP; with the switching explained, it became the fix. All devices moved to one subnet, and Claude found the new addresses over mDNS.
- The user reserved all four addresses on the router. After a router restart every device kept its address. (The reservations themselves were not visible to Claude.)
- Final result, reported by the user: everything in the test list worked, including both rooms, both Wi-Fi networks, On after Off, and Samsung text. Why Samsung text failed the first time was never found.

- Started the UX pass (the user is a UX professional). Dark mode already followed the iPhone. Rebuilt the DIRECTV search buttons as three equal, single-line buttons; Claude's first version truncated at large text sizes, caught in a simulator.
- A simulator run for screenshots used the real IPs and connected to the living room box. Later runs left out `Rooms.plist`.
- After that reinstall, iOS said the app was unverified. Verify failed three times on Wi-Fi and worked on cellular; the cause in the phone's Wi-Fi connection was never found. Steps are in the README.

- The user couldn't tell what the icon-only channel and Play/Pause buttons did ("keyboard icon" was Guide). Added visible labels and a rule: button labels never wrap, ordinary text may. The user checked it on the phone and kept all of it.
- Play/Pause goes to the DirecTV box even when the Samsung is highlighted. Which streaming apps respond to it is still unconfirmed.

- The custom device selector and the room picker in the navigation bar didn't look like standard segmented controls, and "Living Room" nearly touched its segment's edge. Both are now system controls, with status in labeled rows. The user approved it on the phone.

- Tested the room control with 3 to 5 rooms: long names crowded, then truncated. First made it adaptive, then the user asked for a menu always, full width, so Settings moved into the menu. Also fixed "No rooms" showing after removing the selected last room. A Bluetooth nearest-TV idea was raised and dropped.

- App icon: three concepts drawn in code; the user picked the remote, asked for a flat background and no typed lines, and added chevrons and a yellow line. Claude's tweak (thicker chevrons, four dots) was for legibility at home-screen size. VS Code quit midway; no work was lost.

- Teal color scheme. Claude first changed only the accent; the user expected tinted backgrounds too. Tinting them exposed muddy gray system buttons, a black text field and gray Settings rows, which got matching colors. The icon's own teal was too light for small text, so darker and brighter shades are used. The user approved it on the phone.
- Not verified: the pairing screen's new colors, contrast of the gray hint text, and Play/Pause in streaming apps.

- Reversed the standard segmented device control: after using it, the user found it too small, with status lines separating it from the buttons it controls. A larger custom control with status inside each segment came back, pinned while scrolling. The user then asked for more padding, with extra below the text.
- Claude's first version had Pair and Connect at different sizes, and the teal round had truncated the text field's placeholder. Both were caught in simulator screenshots and fixed.

- "Constantly trying to connect": the trigger was almost certainly the phone's Wi-Fi being off for app verification, but it exposed real bugs: no short time limits, reconnecting on every return to the app, and On retries canceling attempts in progress. Fixed, and the app now detects missing Wi-Fi.
- Then "Could not connect to the server": the TV was most likely still starting and refused connections, and tapping Connect canceled the retries. Now it waits longer, and the jargon is gone. (An earlier round had deliberately shown raw system errors; they meant nothing to the user.)
- The TV connected afterward. Retry counts were measured in the simulator against addresses that never answered or refused.

- Automatic TV check: while the box is connected, the app asks the TV's info address every 10 s and connects when it answers. Tested in the simulator against a stand-in TV. The first two installs failed because the Mac couldn't reach the phone, a third was interrupted, and the fourth worked.
- The user reported that everything on the test list worked on the phone: steady status with the TV off, connecting after the TV's own remote turned it on, no reconnecting after Off, and On. Which room was tested, and whether the TVs report `PowerState` in standby, isn't recorded.

- Simulators for other iPhones: Claude's first steps named a window and the Simulator app that Xcode 27 no longer has. The user found the right way in, **Manage Devices…** in the device menu. Steps are in the README.

- Running on a simulator doubled as a new-phone test. The box connected with the shared certificate; the TV showed "Needs approval" with no prompt visible, because its request had timed out. The user got it connected after Claude's steps (which one did it isn't recorded). The app's message pointed at a prompt that was no longer there, so it was reworded. The new wording has not been seen on a phone yet.

- Numbers in DIRECTV search took several rounds. The user mapped the keys and sent a photo of the numbers page. Claude's tests passed on a model of the keyboard every time, but the model shared Claude's wrong assumptions about the TV.
- Failures: New Search only reset the app's memory; DIRECTV remembers the page, so "apollo 13" came out wrong; "movie" was one key off after `abc` (an m became Delete and erased the space); then spaces stopped working. Why some of those failed was never settled.
- Claude's worst version made New Search send 73 blind presses, including an OK, wherever the TV was. The user hit that from Home. Claude stopped guessing and asked for facts.
- The turning point was the user's: having to tap New Search isn't intuitive, and Home, Left, Up, OK always opens an empty search. Send now does that first, which removed the need for the blind presses. The user reported that all the tests worked. The cost is time: about 22 seconds for "apollo 13 movie".
- The user also asked where the code came from. Answer: known protocols and open-source references, except the DIRECTV keyboard, which came from the user's own observations.

- "Why do we even need a New Search button now?" The user's question removed the whole button row. Text now stays after Send (the user's idea) with a small × to clear it.
- After many reinstalls the phone refused to open the app, and the earlier Wi-Fi trick no longer worked. Going straight to Verify on cellular did. The user called the steps crazy. Why it happens is still unknown; from now on, changes are grouped into fewer installs.

## 2026-12-01: From typing to "get me there"

- "27 hours" in Netflix: Send did nothing. The app's hint promised Netflix, but only YouTube had ever been confirmed.
- The user then explained the real problem: knowing where a show is, finding one when you don't know (especially foreign shows), and not having a different keyboard in every app. That changed the plan from typing to opening the right app.
- The user ruled out mapping more on-screen keyboards, because Netflix had already changed its UI within a year.
- Experiments were sent from the Mac with a small script, so nothing had to be installed or verified. The Mac couldn't reach the devices at first; the user's next test connection worked. The likely cause was macOS's Local Network permission. Claude had already blamed the TVs for being off, from a check that was probably blocked the same way.
- Netflix ignored letter keys, title links (running and closed) and search links. Claude's first letter-key test was unfair: the highlight was on the tab bar, not the keyboard. A leftover voice search looked like a success for a moment.
- Hulu ignored letter keys and text. The Search key opens Google's voice prompt, and text sent to it did nothing.
- Google voice search opened Stranger Things in Netflix and Ballard in Prime, but missed "Toos: The Van der Valk Kidnapping". TMDB found all three test titles and the right service for the two that stream.
- All five apps open by link, so they became buttons. "None of the buttons work" on the phone was never explained: the messages matched, and the app's code worked from a simulator. A dead connection is the best guess. Adding a silence check (and reinstalling) was followed by "that worked".
- The user suggested showing the git commit in the app. Because builds are tested before they're committed, it also shows "+" and the build time.

- "I don't know what actually works": the text card promised more than it did. It now offers only searches that work. The app buttons became the apps' own icons.
- The user found that a second YouTube Send added to the first. Delete worked from the Mac, but right after 12 quick Deletes the box switched to Hulu, so deleting blindly was dropped. The user pointed out YouTube's on-screen Clear button; using it would mean another layout map.
- A YouTube search link worked at once, with no keyboard, and so did Prime. Apple TV (after a login and a prompt spoiled the first tries) reached search but dropped the words. Hulu showed a playback error.
- The user suspected the polling of bringing up approval messages. In tests, a stand-in TV that dropped the app without a reason was tried 5 times in 48 seconds; Claude had seen the same retries earlier and called them intended. Fixed (1 or 2 tries). Whether that is what the user saw isn't known.
- Checked in on request before the new version was tried on the phone.

- Find it: the user wanted ratings next to where a show can be watched, to stop searching IMDb, Rotten Tomatoes and Ebert on two phones. TMDB covered series as well as movies.
- Ratings took several turns. Claude promised Rotten Tomatoes scores from OMDb, which had none for seven titles, and said no Ebert score was available. MDBList had both. IMDb was removed as meaningless, then came back as a fallback when the user showed that "Toos" had a rating there and nowhere else.
- The user's two examples (Mad Men, The Brothers Grunt) showed that nothing made a bad show look bad. Added a color dot beside each number, and review counts the way Rotten Tomatoes shows them.
- "24" in DirecTV brought up an approval message once. The phone had both TVs' approvals saved, so the cause is unknown.
- Checked in on the user's request; the report didn't say what had been tried on the phone.

- The version label confused the user: a build tested before check-in shows the previous commit with "+". Check-ins are now one commit, and a matching build is made from it when asked.

- Tagged v1.0.0 (commit `03daae2`) and pushed it. The changelog heading and the app's version number were set to 1.0.0 in the commit after it.

## 2026-12-02: Turning on, switching inputs, and knowing when to stop

- The user cleared three old "iPhone Remote" entries from the TV's device list; the repeat approval prompts stopped. Two prompts seconds apart remained unexplained, so a connection log went into Settings. It explained every later problem.
- Find it on the phone: dictation, a foreign title and the rating links worked. App icons from results showed the gaps: Netflix and Hulu showed "There was an error playing this video", nothing turned the TV on, and the TV on a Samsung screen hid everything.
- Tested from the Mac: `netflix.com/title` opens Netflix cleanly; every Hulu link shows the error, but OK closes it. The box ignored Wake and Home as input switches; the TV's `KEY_HDMI` worked, `KEY_HDMI2` didn't.
- Wake-on-LAN, ruled out on day one because of Apple's multicast entitlement, works when sent straight to the TV's address. The box's own way of turning the TV on worked only sometimes.
- Switching inputs failed in a way the log made plain: each switch makes the box bring up DIRECTV's live TV, sometimes at once, sometimes 6 s later, sometimes as only a pop-up. Claude tried pressing HDMI once, remembering the input across launches, waiting for the takeover, and reopening the app. Each fixed one case and broke another; one version opened every app out of sight.
- Claude's own bugs found by the log: a fallback that slept the box while the TV was starting, an extra OK that left Hulu blank (the user force-stopped Hulu), stale reopens, and an app link sent to a box that was still waking.
- The user called it: "I am ready to give up and move on." The rule is now that the TV stays on the DirecTV input for app icons; the app doesn't switch inputs.
- Design requests from the user: dark red error text, the system close button, and full-width red buttons for Clear Log and Remove Room.

- The issue list was rewritten without done items, with details on every limit and improvement. The pairing screen was checked in screenshots and two small fixes made (dark red errors, "Start pairing").
- Tests: the user asked whether unit and integration tests could run in Swift in the Simulator without a TV. They can: 19 unit tests (including every 2-character DIRECTV search against a model of its keyboard) and 18 integration tests against a stand-in box and TV that behave as the connection log showed. The app connects to nothing while tests run, since the real rooms are built in.
- Claude broke the app on purpose three times; each time the right tests failed. But the integration tests were flaky (a different one failed in 3 of 8 runs): earlier tests' connections reached the next test's stand-in, the speed-up setting leaked between tests, and at 10× speed the 8-second connection timeout became 0.8 s. A run of ten looked hung to the user (each run takes about a minute).
- Coverage: about 28% of the app overall. The connection and keyboard logic is mostly covered; the screens aren't.
- New rule: `scripts/test.sh` must pass before every install and check-in.

**Next:** consider muting the green/red power buttons and darkening hint text; shorten DIRECTV search typing; decide whether to make the repo public again. Free signing expires after 7 days, so the app needs reinstalling weekly.

## 2026-12-03: Writing it up for LinkedIn

- The user asked for an article for readers who aren't developers, outlined as Problem, Discovery, Exploration and Final Result. Claude drafted it in a shared doc from this journal and the changelog, written as the user.
- The user edited the draft and asked Claude to check it. Their change to the research time ("under two hours") left "By the end of the hour" in place further down; Claude caught it, with three small wording fixes. Applying them removed two of the user's own words ("which", "Deco"), as asked.
- Screenshots: the Simulator can't be tapped from the command line, so Claude added a throwaway UI test to a copy of the project. It took the screens, scrolled, and typed a search. The copy used addresses that can't reach anything, at the user's choice, so the screens show the devices as not connected and the app icons faded.
- Answered a question the user had never checked: the remote screen doesn't fit even on the largest iPhone. The volume and channel buttons sit below the fold. The two halves were joined where they overlapped, beside the Find it results for "Breaking Bad".
- The build label in the screenshot showed "+" because the copy had extra files, and an early-morning build time; it was left out of the image.
- Claude assumed the user's teaser text would open the article and suggested merging it. It was for the LinkedIn post itself, meant to make people click without repeating the article. Then a quote marker in Claude's answer got in the way of pasting into LinkedIn.
- The article was posted: https://www.linkedin.com/feed/update/urn:li:ugcPost:7534184385164746752/
- The user asked about a follow-up article on the technical side, which needs the code public. Claude scanned all 30 commits for addresses, MAC addresses, model numbers, Wi-Fi names, keys, the certificate and private config files; none were there (a first match on "Deco" was only `decode`). The user made the repo public: https://github.com/javaswinger/agentic-tv-remote
- Drafted a second, technical article from the README's protocol notes and this journal. While checking facts, Claude found that the first, already published article said "five fixes" for input switching; the journal lists four.
- Release v1.1.0: six changes made after the v1.0.0 tag had been listed under 1.0.0 in the changelog. They moved to a 1.1.0 section with the tests. The user hadn't found how to make a GitHub release; Claude made it with `gh release create`.
- For the technical article's picture, the user remembered the icon concept sheet. It survived in an old scratch folder. Claude suggested an architecture diagram instead (phone, TV, box, ports, protocols, internet lookups), drawn as SVG and rendered with headless Chrome. The first render had the internet arrow crossing the WebSocket arrow; rerouted.
- The user asked whether the screenshot test had been saved. It hadn't: it lived only in a throwaway copy. It's now in the repo with a `-screenshots` launch option (demo rooms ending in `.invalid`, which never resolve, so nothing real is reached and the real rooms aren't overwritten) and its own scheme, so `test.sh` is unchanged.
- The first run of the new joining script cut the remote off at the Back row. A thin strip of plain background matched in two places; a taller strip finds the one right overlap. Checked against the earlier screenshots, which still join at the same place.
