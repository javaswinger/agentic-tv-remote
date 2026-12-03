# Prompts

Every prompt used to build this app, in order, with what it led to. Prompts are quoted as typed, typos included.
Private details (model numbers, network gear) are replaced with `[brackets]`.

**Phase 1:** Sunday, 2026-11-29, in the Claude mobile app (iPhone). 24 prompts, about 75 minutes of active time.

---

## 1. Describe the idea (8:46 AM)

> I want to discuss if you can help me build an iPhone app just for my wife and I to control our Samsung TVs and the apps on the TV - everyone of them have a different way to enter text so I want to trap all input on the TV and allow me to either use voice or my iPhone keyboard to type text - second feature would to control turning it on/off and changing the volume - third feature is direct TV is our provider and uses a USB controller interface so allowing text would be great as well

→ Claude researched the Samsung and DirecTV control APIs, explained what's feasible, and was upfront about the main limit: apps that draw their own keyboard can't receive typed text. It asked for TV models, the DirecTV device type, and whether a Mac was available.

## 2. Answer the questions

> I do have a Mac but I think my developer license expired but I can fix that once everything is working - I will take photos of both TVs and I DirecTV devices plugged into our TVs by USB

→ Explained that a free Apple ID is enough to develop (apps expire after 7 days), and listed which photos would help.

> *[4 photos: both TV labels, the DirecTV device, its remote]*

→ Identified both TVs as recent Samsung Tizen models and the "USB controller" as a **DirecTV Gemini Air running Android TV**; USB was only for power. This changed the plan: use Google's Android TV remote protocol for the box. Claude also found DIRECTV's warning that enabling Developer Options permanently disables DIRECTV content, which ruled out the risky shortcut. It proposed three 10-minute tests with existing apps before writing any code.

## 3. Test with existing apps

> I was able to connect to one of the TVs using Google TV but I was not able to keyboard or navigate controls as I think it got confused with TV and DirecTV

→ Explained that the Google TV app can only control the DirecTV box, never the Samsung, and listed three likely causes.

> I paired successfully and I am on the TV screen and the arrow buttons do not work - if I use the TV remote to navigate to a menu item then I can push the center button and that works but it went to DirecTV home page

→ Diagnosis: the arrows *were* reaching the box, but the TV was showing its own screen. OK woke the box, and HDMI-CEC switched the TV's input. That also showed power-on through the box could work. First sketch of the "two brains" design (Samsung connection + DirecTV box connection).

> Typing on the Google Tv app when in DirecTV on the TV does nothing

→ DIRECTV's app draws its own keyboard. Claude proposed three follow-up checks: arrows, voice, and typing in a different app.

> DirecTV work using Google TV voice but using my phone to navigate DirecTV keyboard is way too painful

→ Clarified the idea: the *app* would do the arrow presses automatically while you just type. Asked for a photo of the DIRECTV keyboard.

> *[screenshot of the Google TV app]* When I opened the YouTube app on the TV the Google TV app has nothing available

→ Pointed out this was the app's playback screen, not the remote. Also flagged that the Samsung and the DirecTV box each have their own YouTube app.

> When I do that it takes me to the Google TV home page - let me check the DirecTV YouTube app instead - yes that worked

→ Confirmed: **typing works in normal apps on the DirecTV box**. Only DIRECTV's own search needs the workaround.

> *[screenshot of SmartThings scan]* SmartThings app will not find my TV and only our neighbors unless [TV's default name] is somehow the name of my living room TV

→ Looked up the model and confirmed that name was Samsung's default name for this TV.

> I added the TV to smart things app but was not able to use microphone and key oars did not appear but I was able to use smart things to navigate around and open YouTube

→ Design simplified: **run streaming apps on the DirecTV box**. The Samsung handles power, volume and navigation, and Samsung typing becomes a bonus. Claude laid out the build order.

## 4. Network problem

> Another feature I need is I have a mesh network and instead of fogging the base station I have to connect to mesh to locate and use devices - annoying for sure

→ Diagnosed two separate networks (a second router), suggested fixes, and planned saved device IPs in the app.

> *[screenshots of the mesh app]* [mesh brand] mesh network with one base station and 3 pods

→ Confirmed the mesh was running as a router. Recommended turning off the provider router's Wi-Fi (simplest) and reserving the devices' IP addresses.

## 5. Map the DIRECTV keyboard

> *[photo of the DIRECTV search screen]* DirecTV keyboard

→ Read the layout (2 rows × 13 letters) and spotted the remote shortcuts on the delete and space keys. Drafted the key-press planner in Swift. Asked where the highlight starts and whether the shortcuts work.

> No key is highlighted in Samsung TV keyboard as it defaults to voice icon - double back icon button deletes the previous character typed - double forward icon button adds a space after the last character

> "a" highlight with down arrow

→ That was the last unknown. **Claude built v0.1:** a SwiftUI Xcode project of about 1,300 lines. Before delivering it, Claude downloaded the open-source libraries Home Assistant uses and decoded every message the app sends against Google's protocol schemas. It also simulated the keyboard paths.

## 6. Make it a public repo

> I would like to create a GitHub public repo for this as long as all custom IPs and sensitive information is handled in external property file

→ Moved the Apple team ID, bundle ID, room IPs and certificate password into git-ignored config files. Removed the private key from the repo and added a setup script that generates it on your Mac. Checked that no secrets were committed. Claude couldn't push to GitHub from the phone session, so it handed over a ready-to-push repo.

> I expect to constantly change things until it all works - also I need a README that contains info like the APIs being used to access the Samsung TVs

→ README now documents the Samsung WebSocket API, the Android TV remote protocol, and how auto-typing works. Added `CHANGELOG.md` and an open-questions checklist.

## 7. Plan the next phase and the article

> I will switch to using my Mac with my Claude license as I use VS Code daily

→ Recommended Claude Code in VS Code and offered a `CLAUDE.md` so the new session starts with this context.

> In the end I am going to write an article on the process that was followed and how I used Claude agentic coding for everything

> Yes please

→ Wrote private Phase 1 notes (timeline, turning points, architecture diagram, article angles). Added `CLAUDE.md` and this repo's `docs/JOURNAL.md`, with a rule to update the journal every session.

> I would rather not publish those IPs either

→ Moved model numbers and network details into a git-ignored `CLAUDE.local.md`, made the public files generic, and rewrote git history so the details never appeared in any commit.

> What is a good name for this project in git? I only care about direcTV and Samsung TV so I think the purpose is more how to use agentic coding and the prompts used to create a useful app for personal use

> Let's start with what we have done so far as the starting point

→ Suggested names (`remote-by-prompt` and others) and wrote this file.

## 8. First build on the Mac

> ead CLAUDE.md, the README and docs/JOURNAL.md, then run the build and fix any errors.

→ Xcode and XcodeGen weren't installed, so the real build couldn't run. Claude compiled the sources another way, fixed the one compile error, and found that private files had been pushed to the public repo.

> I cannot find how to make the Github public repo private

→ Claude gave the command and the website steps.

> *[pasted output of the failed command]*

→ The command had wrapped onto two lines. Claude reran it on one line and confirmed the repo was private.

> I deleted the repo

→ Claude confirmed it was gone from GitHub, warned that the local history still held the private files, and proposed a local cleanup.

> yes go ahead

→ Added `.gitignore`, rebuilt and purged the local history, replaced the certificate and password, and scanned every commit.

> yes to both - I install Xcode already so how do I install XcodeGen?

→ Switched commits to a noreply email, pushed to a new private repo, and installed XcodeGen with Homebrew. The unsigned iOS build succeeded; the signed build needs a team ID.

> I an stuck on this step: With a free account, open TVRemote.xcodeproj, choose your Personal Team under Signing & Capabilities, and look for DEVELOPMENT_TEAM in Build Settings.

→ Claude read the team ID from Xcode's settings and filled in the git-ignored config.

> in Xcode it says the app is running but I don't see an icon on my iPhone - I definitely forgot to mention that my iPhone is a 12 pro so I hope that will not be a problem

→ The phone was fine; the app wasn't installed. Claude installed it from the command line.

> I got "TV off or unreachable" when I tried to connect to "Samsung TV" and I am on the same network

> I never made the [mesh brand] changes so maybe that caused the problem?

> my iPhone IP = [IP] I am currently in the living room so should I check that [IP] is the Samsung TV IP?

> my iPhone IP as the previous one was typo = [IP]

→ The app was using the example IPs. Claude found the real ones over mDNS.

> it connected to the Samssung TV

> I get an error: Couldn't connect, Pair it, or check the IP

> I had to pair it first

→ First pairing and first control of real hardware.

> 1 yes 2 yes 3 yes 4 yes 5 sending text did not work 6 off worked but now I cannot turn it back on. I think the Samsung TV and DirecTV should be a segmented control to show which one is currently active as I tap one (which are both connected) and On/off buttons do not work for eithe

→ Added the segmented control, reworked On/Off, and made connection errors specific.

> I turned the TV off which makes me think the app cannot connect with the Samsung TV is off

→ Correct: the TV had dropped off the network, but the box hadn't.

> now everything is working - my iPhone 12 pro prefers using the "[provider Wi-Fi]" WI-FI connection of [IP] so if I received a text it automatically switched to that network or if I search on my phone as sometimes using "[mesh Wi-Fi]" I get network unreachable from the living room or dining room

→ Two separate networks. Claude recommended Access Point mode on the mesh.

> I switched [mesh brand] to be "Access Point" and rebooted the living room TV and direcTV device

→ Everything landed on one subnet; Claude found the new addresses.

> on my provider's router how do I reserve IP addresses?

> I turned on the master bedroom TV

> I am in the router now as I found the password so what IPs do I need to allocate in Home Network > IP Allocation ?

> I allocated all of them can you check them for me?

> I restrated the router

→ Claude listed the addresses to reserve, found the bedroom TV, and confirmed all four devices kept their addresses after the restart.

> I verified everything worked - go ahead and wrap-up

→ Updated the notes, scanned for private details, committed and pushed.

## 9. UX pass

> I work with to change some of the visual things that are bothering me a lot since I am a UX pro

> 1. automatically detect dark mode from iphone device

→ Already worked; Claude checked both modes in the simulator.

> 2. DirectTV search buttons look really bad as the buttons should all be the same size and no wrapping text ever: a. switch to New Search b. Spaace text is wrapping

→ Three equal, single-line buttons: New Search, Delete, Space.

> when reinstalled I got unverified - no problem except I don't remember the steps

> I only see Verify and I tried it 3 times and it did not work

→ The app's signature and profile were fine. Claude suggested verifying over cellular.

> over cellular worked - I don't understand that so it has to be documented

→ Added the steps to the README, including that the cause is unknown.

> DirecTV search buttons look great

> text I don't mind wrapping but wrapping buttons are horrible

→ Made one-line button labels a rule across the app.

> 3. I don't know what the bottom three buttons do: a. up arrows b. keyboard icon c. down arrows

> that was on DirecTV at the very bottom. I also don't know what the fast forward button does (>||)

> btw: maybe I don't need the 3 bottom ones on DirecTV

> I see what they do now on DirecTV

> Play/Pause is only useful if it works with apps like Netflix, Amazon, AppleTV etc.

→ They were Channel up, Guide, Channel down and Play/Pause. Added visible labels.

> I need to see them on my phone first

> those changes are all worth keeping

→ Installed on the phone, approved and committed.

> 4. the device list at the top does not look like a standard segmented control and "Living Room" does not have enough horizontal padding and then "L" and "m" almost touch the edge

→ Replaced both the room and device selectors with standard, full-width segmented controls.

> those all look good

→ Approved and committed.

> what happens if I add another room to the top segmented control?

> I don't need the volume and mute buttons labelled

> 5. I need a more reasonable icon that the Apple default app icon

> 2 and let me apporve it before fixing the icon

> btw: can we use bluetooth to determine which TV is closer to me and set that as the default selected mnenu item?

> 1. I would like to always see a menu instead of a segmented control and have the menu button span the whole width 2, forget the Bluetooth suggsstion

→ Full-width room menu with Settings inside, plus a fix for removing the selected room. Three icon concepts drawn.

> approve the menu change. for icon - none of my iphone apps use gradients for icon backgrounds so get rid of that in C. - I like C. the best but remove the prompt as that is just noise - maybe add thin white chevrons around big round button on remote and add vertical yellow line in the middle of the big round button

→ Menu committed; icon C redrawn.

> VS Code quit by accident - so what happened with last commit and changing the icon?

> I committed the changes. can you show the icon in Preview agaib for me?

> go ahead with your tweak

> icon is fine so push it

→ Nothing was lost. Icon finished, installed, approved, committed and pushed.

> last change - now I want to use the teal in the color scheme for the app

> btw: I always use two hands so no need changes for that

> I was also expecting a very light teal background instead of white for light mode and dark mode could duse a very dark teal instead of black

> that is good - that is all I have time for today

→ Teal accent, backgrounds, cards and buttons in both modes. Approved and committed.

> check it in and I will test it for a couuple of days and create a list if I find anything

> something is still off as the connection should be at the top like it is and I liked the previous version with the green status indicator on the psuedo segmented control so I see easily see whether I have to connect or verify before doing anything - but currently the segmented controls are so small that it is not obvious what the controls at the bottom apply to since the status message are in the way

> btw: everything else in the UI I really like

→ Larger device control with status inside, pinned below the room menu.

> those buttons are much nicer and just need a bit more vertcal padding around text on top and bottom with more added to the bottom than the top

→ 11 points above the text, 15 below.

> that is so much better - commit and push that=

→ Committed and pushed.

> one thing I have notice that is happening now is I am in the living room with the TV off and the app is constantly trying to cocnnect but fails to connect - seems like a bug

> my WI-FI was off on my phone to verify the app

→ Time limits, Wi-Fi detection, and no needless reconnects.

> DirecTV worked and I was able to turn on the TV but Samsung TV did not work as the error is: Could not connect to the server - I don't even know what "server" means

> now it connected - but I had to finish logging into DirecTY is appears

→ The app waits longer for the TV to start, and errors are in plain language.

> if the app can connect to DirecTV then it has to be able to connect to the Samsung TV

> check in everything now and add 1,

→ Committed and pushed, then started on checking for the TV automatically while the box is connected.

> my phone is corrected again

→ Installed on the iPhone on the second try.

> it all worked

→ Automatic TV check approved; notes updated.

> how do I use the simulator to test others devices - my [family member] has a iPhone 15 and for publishing a writeup I would like to take screenshots of different devices

> this step does not work in the Xcode I have: In Xcode, choose Window > Devices and Simulators > Simulators.

> I tried another way by click on the devices in the main Xcode window and then selecting "Manage Devices..." at the bottom

> how do I put the TV Remote app on one of the simulator devices?

> please document these in the README

→ Simulator and screenshot steps in the README.

> anything special I have to do to get TV Remote to connect to the TVs in the simulator? I assume I have to change the settings only the first time

> when running in iPhone 18 Pro I see "Needs approval" for Samsung TV but no message is on the TV since my [family member] is watching DirecTV right now

> that worked so that was a good test for the app

> fix both and check it in

→ Clearer approval message, approval steps in the README; committed and pushed.

> install it

> the USB was not fully inserted - now install it

→ Installed after pairing the Mac and iPhone again.

> last big part - I want to try to undrestand the code itself so I looked at TVRemote/AndriodTV and SamsungTV and DirectTVKeyboard and the code is semi-complicated so I am curious how Claude generated this code - did it find existing document or code examples and what part of the code is interesting to learn?

→ Explained the sources, and what to read first.

> was there something needed to enter numbers for searches I needed a screenshot?

→ Asked for a photo of the `123` page and how the arrows behave.

> 1. when on initial search, pressing left arrow then highlights "123"
> 2. when on initial searchm pressing right goes to "b"
> 3. when on "a" and pressing left arrow then highlights "123"
> 4. when on "n" and pressing left arrow then does to main DirecTV left side menu
> 5. when on "123" and pressing OK, theh "abc" is highlighted
> 6. when pressing any number it stays on the number keyboar
> 7. when on "123" the only way to go back is to press "abc"
> 8. "Delete" and "Space" on the "123" keyboard work as suspected and using right arrow on either os these goes nowhere, which is the same behavior as on the "abc" keyboard
> 9. when on "6" and pressing left arrow then main DirecTV side menu is displayed just like in 4 above

> *[path to a photo of the numbers page]*

→ First version with numbers.

> 1. "New Search" button does not clear the existing text so I don't know what it is supposed to do
> 2. when using side menu for search it does not clear the keyboard so "apollo 13" was a mess as it assumes at the "abc" keyboard
>
> those have to be fixed before I continue

→ New Search tried to find its place with blind presses.

> first 3 worked but then "apollo 13 movie" failed as it typed "apollo 13pwjf"

→ Every letter was one key too far right; the app now goes to a known key first.

> 1. found a new issue, I have to be on the search screen in order to use "New Search" or crazy things happen - I went Home and then pressed "New Search" and that did not send me to search page as I expected
> 2. for "apollo 13 movie" I got "pollo13movie" as not spaces were inserted
> 3. then "60 minutes" resulted in "nr51 039"
> 4. "apollo 13" resulted in "13"

→ Claude stopped patching and asked for facts.

> btw: forcing me to use "New Search" eeverytime is not intuitive so maybe those errors are pilot errors

→ Not pilot errors. Proposed that Send do everything.

> I think to make "New Search" really work, press Home, press left arrow, press up arrow, press OK that will open a new search that is empty

→ Rebuilt around that route.

> they all worked so we have success - check it in

→ Notes updated, committed and pushed.

> why do we even need a "New Search" button now?

> or "Delete" and "Space" either so remove the row

→ Row removed.

> btw: I do not want the text field to clear so can't I just use the iPhone keyboard to fix the text?

> yes add a small "x" icon at the end of the text field to clear it

→ Text stays after Send, with a × to clear it.

> now I cannot laucnch the app - before I had to tap the app, turn off Wi-Fi and then try again and then turn on Wi-Fi to use the app - that does not work now

> that worked - thse steps are crazy but I think I just have to do them each time

→ iOS was refusing the app until verified. Clearer steps in the README.

> check it in

→ Committed and pushed.

## 10. Finding and opening shows (2026-12-01)

> when I opened Netflix search then typed "27 hours" - pressing "Send" does nothing
>
> I thought each app has a different keyboard layout

> I would like to support the ones we commonly use which are: 1. Netflix 2. Hulu 3. AppleTV 4. YouTube

> is there a way to get a kist of apps on Samsung TV and also list on DirecTV ?

> this is the real problem I am trying to solve - sometimes we know where a show is that we want to watch, like on Netflxi; sometimes we know a movie or show is out but we don't know where it is (if I search for it on SamsungTV I expected it to find it on anywhere but that does not always work especially for foreign shows; it would be nice to have a list of apps to open then and automatically go to the search box; lastly I hate having each app with its own keyboard so I am hoping they all allow entering text without using the keyboard in the app

→ The goal became "find it, then get me there" instead of typing.

> one more nuance - some of the saame apps are on SansungTV and DirecTV but some of the access only works thru DirecTV

> *[list of five apps, including Amazon Prime, that work on both]*

→ Everything opens on the DirecTV box.

> Netflkix is open in DirecTV

> the TV is on and Netfix is open in DirecTV

> now both SamsungTV is on and DirecTV is open

> *[output of a test connection that succeeded]*

> living room and I am DirecTV Netflix search screen

> nothing appeared in search field

> in Netflix the magnifying glass is highlighted and so one key to the left went to the Home tab which is to the right of the magnifying glass

> down goes to space button which is highlighted

> nothing appeared

→ Netflix ignores letter keys.

> in the last year Netflix changed the UI so I would prefer not doing what we did in the SamsungTV part of the code as it also would break if DirecTV changes anything about the keyboard in a future update

→ No more keyboard mapping.

> start with 1

> nothing changed

> YouTube opened but most apps now require selecting a user even  if one one exists - now I am still on Netflix search - should I try Netflix home page instead as starting point?

> ready

> nothing changed - so I exited Netflix and now on YouTube

> I am on Netflix Home

→ Links open apps, but Netflix drops the title.

> I am in the Hulu search screen on the letter "A"

> nothing

> yes Hulu has its own keyboard which is different from Netflix - thus one of the reasons for this TV Remote app

> try searcg

> "Stranger Things" using microphone returned a list - I selected one of them and it opened it in Netflix
>
> "Ballard" using microphone returned a single Amazon Prime link - when selected opened in in Amazon Prime and waited for me to select an episode
>
> "Toos: The Van der Valk Kidnapping" - exists on Netflix but the list returns links to real life news stories
>
> "27 hours on Netflix" using microphone did not work as it opened Netflix on the search page with that actual text in the search box, which does not match anything

> ready

> I was on Netflix search with text "127 hours on Netflix"

> ready

> Empty - and previously I said "127 hours on netflix"

→ Voice is the only route found into Netflix's search.

> Add the buttons so I can test it and I now have an API key for themoviedb.org

> none of the buttons work

> btw: I saved the TMDB API key

> I am in the living room - maybe showing the Git commit hash as the version at the bottom of the app as "TV Remove app v#" would be helpful

> that worked

> check it in

→ App buttons, version line and reconnect after silence; committed and pushed.

> does the Apps search supposed to work?

> only problem now is I don't know what actually works in the App
>
> I want to switch all of the App buttons to be the app Icons instead of text - those are useful as they open the apps and I can use the navigation arrows to move around

> install it

→ App icons; the text card names only what works.

> YouTube in DirecTV is broken if you fix text sent as the secnd Send does not clear the text

> btw: also it appears that the approval messages appear too frequenctly now - I was expecting maybe once with each new app deployed on the phone but the polling must be doing something to make it appear more often

→ Found and fixed repeated connection tries.

> when following your sequence: 1. "xyz" worked 2. "abcxyz" appended to the end so resulted in "xyzabcxyz"

> YouTube keyboard is still open and current text is "xyzanc" from my searches"

> go ahead as it is currently on YouTube search - some of the keyboards have a "CLEAR" button like youTube

> "cats" was in the search and the results appeared - no approval messages

→ YouTube is searched by link.

> test Prime

> that worked!

> Apple TV app must have updated as I had to jump thru hoops to login but now it is working

> I am on the DirecTV home page now

> Apple TV forced me to accept a prompt - I am back on DirecTV home page now

> it is on the search page but no text appears

> no, still empty - typing manually works

> no my "age" is still in the search
>
> go Hulu

> I have to select my user every time in Hulu

> in Hulu - this time it did not force me to pick a profile

> message appeared "Oops. There was an error playing this video."

→ Prime added to Send; Apple TV and Hulu open only.

> install it and check it in

→ Committed, pushed, then installed.

> those all worked - I got an approval message when I searched for "24" in DirecTV - "Prime" search also worked eventhough not in your testing list

> so give up on Hulu and Apple TV for now as the icon buttons can open those and then I have to use their keyboards with the hardware remote as a work around?

> let's move onto "Find it" implementation using TMDB - I would love to see the ratings along with the title and where can be watched as my [family member] and I loose so much time do that by searching on our phones for iMDB and Rotten Tomatoes (my [family member] uses Roger Ebert ratings also) - does TMDB work for TV shows also?

→ Find it built: matches, services, and links to rating sites.

> I have an OMDb API key npw

> forget the Roger Ebert

> Local.xcconfig has both keys

> btw: remove the IMDB ratings as they don't mean anything

> is there a key for Rotten Tomatoes?

> I added the MDB key

→ MDBList had Rotten Tomatoes scores, and Ebert's.

> yes to 1 and 2 - except I would rather see "Critics" and "Audience" on the labels and "Toos" does have ratings: [IMDb link]

> this is an example of great reviews: [IMDb link to Mad Men]
>
> this is an example of a bad show: [IMDb link to The Brothers Grunt]

> instead of "No rotten tomatoes score" I would rather see "-" like was done when missing critics reviews
>
> I like how Rotten Tomatoes displsys its data by showing percentage and counts of "Reviews" or "Ratings": [Rotten Tomatoes link to Step Brothers]
>
> Yes please do the above

→ Scores with counts and color dots.

> check it in

→ Committed and pushed.

> remove "v" in the label at the bottom and my phone has "dacbcc8" but I thought it would be "a21e18d" instead

> check it in and install

→ "v" removed; committed, then built and installed from that commit.

> can you show me a full list of all outstanding items?

> this is such wonderful changes today

> I would like to tag this in Git as "v1.0.0" - I would like a ZSH shell function I can call to add a tag in Git and an alias to show all tags that exist for repo

→ Tag created; `gtag` and `gtags` added to the user's zsh settings.

> fix both and push the tag

→ Changelog and app version set to 1.0.0.

## 11. Turning on and switching inputs (2026-12-02)

> fix both and push the tag

> *[a tag command, pasted as text]*

→ Version 1.0.0 in the changelog and app; tag moved to that commit.

> can you provide the list of outstanding items as a task list for a GitHub issue so I can just check them off as they get done

> currently I am wondering why I even need SamsungTV app since everything works thru DirecTV and with MDB searches I don't need that in SamsungTV any more - less is always better

> test volume and off

> when I opened the TV Remote app, and tried to connect to SamsungTV it prompted for approval - once I accepted it with physical remote, I was able to change the volume and turn TV on/off - I like those features so I guess leave the SamsungTV in the app

→ The Samsung connection stays.

> I cannot find any Connection Settings on the Samsung TV menu

> It is not in "Privacy Center" as I checked every item in that section [...] I found the device list under Settings > All Settings > General & Privacy > Connections and there were 3 iPhones so I deleted them all [...] Why do you think these are 2016 models as I just bought both TVs

> I was prompted twice to Allow

> I have only been testing Living Room - two prompts on one TV seconds apart and I responsed allowed them both [...] no prompts

> all the log

→ Connection log in Settings.

> I am working on the items under "Test on the phone" *[six results: Apple TV reminder, Prime hidden behind a Samsung screen, rating links, dictation, a foreign title, Netflix and Hulu errors]*

> ready / No / No - still on Samsung TV home screen / go / try it again as I was doing something else / No / that worked / it moved and then a timeout occurred and it went back the DirecTV

> it is here instead: Settings > All Settings > Connections > Device Connect Manager > Device List

> Access Notification is not there / I deleted "TV Remote test (Mac)" / Netflix opened on the home screen / no that results in "Oops..." message / I would have to see it again - I am on Sunsung TV home page / I am on DirecTV home page ready / When i click OK I am un Hulu on the Hulu home page

→ New Netflix link; Hulu opened then OK; the TV switched before opening.

> 1. worked 2. "Oops" and when OK I am at Hulu home page 3. Netflix icon opens DirecTV but I am in the first show highlighted in DirecTV channels instead of in Netflix [...] if I tap Apple TV it works but if I tap it again I go Live TV and that is the same for all app icons

> 1. worked 2. Apple TV first time in Live TV, 2nd time in Apple TV 3. with TV off, tapping on Netflix showed error [...] orange text on light teal is not the besr - try dark red text instead for errors [...] How do I shared the connection log since it is on my iPhone and I am using my Mac with my iPhone connected by USB

> btw: using a rounded "Done" with text underlined is not standard iOS practice - it should be more like: *[SwiftUI code with Button(role: .close)]*

> In the connection log dialog - change Clear to be a red button that spans the bottom and is always visible using standard SwiftUI: *[SwiftUI code]*

> if SamsungTV is orange and DirectTV green but TV is physically off how do I turn on the TV using TV Remote all? [...] I would make each "Remove room" the same as "Clear Log" change

> btw: tapping "ON" button when DirecTV is green and TV is off does not work

> TV is off

→ Waking the box from sleep turned the TV on.

> same thing right now DirecTV is green so I select it and tab "ON" but TV does not turn on [...] What remains for me to test?

> same thing is still happening as every other app icon tap opens the app but the alternating tab show Live TV on DirecTV [...] read the log

> ready

→ Wake-on-LAN turned the TV on.

> 1. only outstanding issue is the Hulu app icon causes the "Oops" message every time but somehow it is in a weird mode now [...]

> Hulu is still a blank window - how do I fix that on DirecTV? / I forced Hulu to quit and opened it with DirecTV remote to make sure it was working

> I see what is happening now - the delay between be tapping the Hulu button in TV Remote and when Hulu appears is over a minute [...]

> 1. I was on Sansung TV home and tapped Hulu and wanted minutes and nothing happened [...] read the log / 1. Hulu never appeared - read the log / now the text flashes that it is opening the app but nothing happens and message disappears / read the log

> read the log - it is still not working - I am ready to give up and move on

> I think the rule in order to use apps from TV Remote is to set home to DirecTV - so let's go with what you proposed

→ Input switching removed; everything that worked kept; committed and pushed.

> I am not sure which is these still need attention: *[link to the GitHub issue]*

> what do these two mean? - Pairing screen in the teal colors - Why Samsung text failed the first time

> do this: Recommendation: I'll take a simulator screenshot of the pairing screen in light and dark mode, without touching your boxes. If it looks right to you, check it off.

> btw: I need more details on all of the items under: - Known limits - Possible improvements

> pairing looks great

> fix the two issues you found first

> fix the pairing text - comnmit it

→ Pairing screen error color and wording fixed; committed.

> update the issue - can remove checked items

> I push the changes - same code exists on my iPhone?

> install it

> how about unit testing and integration testing? can those be done in Swift and using Simulator without accessing an actual TV?

> add both

→ 37 tests: unit tests and integration tests against a stand-in box and TV.

> btw: is there a code coverage report related to unit tests?

> running 30 minutes seems to be hung? or each set of unit tests take 3 minutes to run?

→ Not hung: ten runs of about a minute each. Flaky tests fixed.

> please do those 3 things

> check it in

→ Test script, testing rule and README section; committed and pushed.

## 12. Writing the article (2026-12-03)

> I am ready for a write up that I will post on LinkedIn using https://www.linkedin.com/article/new/ that covers what was done this week on TV Remote - the audience is not developers but to give an example on how to build custom apps for personal use with an outline like:
>
> - Problem
> - Discovery
> - Exploration
> - Final Result

→ A draft article in a shared doc, written from the journal and changelog, with a closing list of tips for non-developers.

> please check as I made some edits

→ One inconsistency found ("under two hours" vs. "by the end of the hour") and three small suggestions.

> make thesse changes

→ All four made; the user's other edits left alone.

> now I need a single image of multiple screens from the TV Remote within Simulator - I want to show the main screen (although it requires scrolling to see the whole page - I never tried the largesst iPhone to see if it works without scrolling - I also want to show the search results example as that is the best part of the app

→ Asked two questions: the user chose not to connect to the real devices, and "Breaking Bad" as the search. A throwaway UI test in a copy of the project took the screenshots; the two halves of the remote were joined into one long screen beside the Find it results. Even the largest iPhone needs scrolling.

> how about this intro referring to the article: *[a draft teaser]*

→ Suggested a tighter version, assuming it opened the article.

> no this is outside the article and I do not want to repeat what is in the article but tempt people to read the full article

→ Two teaser options that hint at the lessons without telling them.

> can you show me option 2 without the leading "|" as that causes issues when I use it in LinkedIN

→ The same text as plain paragraphs.

> here is my post: *[LinkedIn post link]*

> yes please

→ This entry and the journal entry.

> yes

→ Committed and pushed.

> how about a follow up article that describes more technical stuff - which would mean I should make the GitHub repo public

→ Scanned the whole history for private details and found none; listed what a public repo shows and an outline for a technical article.

> I made the repo public

→ Confirmed it's public and recorded it here.

> can you help me write the technical article draft

→ A second article draft in a shared doc: protocols, the DIRECTV keyboard, Wake-on-LAN, Find it, testing, and working with Claude Code.

> I need to update the tag to be "v1.1.0" and I need to create a release (I don't see how to do this in GitHub

→ Version 1.1.0, changelog fixed, tests passed, tag and GitHub release created.

> v1.0.0 release is not needed

> I would like a different image for the technical details article but I don't know what would be best - how about one of the images we used like the page with 3 different icon images

→ Found the icon sheets from Nov 30 in an old scratch folder and copied them to the Desktop; suggested an architecture diagram instead.

> yes that would be great

→ A diagram of every connection (ports, protocols, the internet lookups) in the app's teal, drawn as SVG and rendered with Chrome.

> looks great - I need a summary for this article like I did before to get people to read the article

→ A three-paragraph teaser, as plain text.

> did you save the test used to create the image "tv-remote-screens.png" as I think that should be in the repo

→ It hadn't been. Added the UI test, a `-screenshots` mode with demo rooms, `scripts/screenshots.sh` and `scripts/compose_screens.py`.

---

## What worked about these prompts

- **Describe the problem, not the solution.** The first prompt said what was annoying, not how to build it, which left room for research to change the plan.
- **Send photos instead of descriptions.** Label photos identified the hardware in one step; the keyboard photo answered every layout question at once.
- **Report what actually happened, even when it's confusing.** "It went to DirecTV home page" was the clue that explained everything.
- **Short answers to specific questions.** `"a" highlight with down arrow` was enough. Claude asked narrow questions, so the answers could be tiny.
- **State constraints as they come up.** Privacy ("all custom IPs… in external property file", then "I would rather not publish those IPs either") changed the repo design twice, and both times the fix was cheap because it came early.
