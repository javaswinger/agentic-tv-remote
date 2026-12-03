import SwiftUI
import UIKit

enum ControlTarget: String, CaseIterable, Identifiable {
    case tv = "Samsung TV"
    case directv = "DirecTV box"
    var id: Self { self }
}

enum TextMode: String, CaseIterable, Identifiable {
    case find = "Find it"
    case youTube = "YouTube"
    case prime = "Prime"
    case directv = "DirecTV"
    var id: Self { self }
}

enum NavKey {
    case up, down, left, right, ok, back, home

    var android: Int {
        switch self {
        case .up: return KeyCode.up
        case .down: return KeyCode.down
        case .left: return KeyCode.left
        case .right: return KeyCode.right
        case .ok: return KeyCode.center
        case .back: return KeyCode.back
        case .home: return KeyCode.home
        }
    }

    var samsung: String {
        switch self {
        case .up: return "KEY_UP"
        case .down: return "KEY_DOWN"
        case .left: return "KEY_LEFT"
        case .right: return "KEY_RIGHT"
        case .ok: return "KEY_ENTER"
        case .back: return "KEY_RETURN"
        case .home: return "KEY_HOME"
        }
    }
}

struct RemoteView: View {
    let room: Room

    @StateObject private var tv: SamsungTV
    @StateObject private var box: AndroidTVRemote
    @StateObject private var wifi = WiFiMonitor()

    @State private var target: ControlTarget = .directv
    @State private var textMode: TextMode = .find
    @State private var text = ""
    @FocusState private var textFocused: Bool
    @State private var note: String?
    @State private var showPairing = false
    @State private var showFind = false
    /// What to look for in the app Find it just opened.
    @State private var reminder: String?

    @AppStorage("typingInterval") private var typingInterval = 0.12
    @Environment(\.scenePhase) private var scenePhase

    init(room: Room) {
        self.room = room
        _tv = StateObject(wrappedValue: SamsungTV(host: room.samsungHost))
        _box = StateObject(wrappedValue: AndroidTVRemote(host: room.directvHost))
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 20) {
                powerRow
                if target == .directv { appSection }
                textCard

                dpad

                HStack(spacing: 8) {
                    labeledButton("Back", "arrow.uturn.backward") { nav(.back) }
                    labeledButton("Home", "house") { nav(.home) }
                    labeledButton("Play/Pause", "playpause") { box.sendKey(KeyCode.playPause) }
                }

                volumeRow

                if target == .directv {
                    HStack(spacing: 8) {
                        labeledButton("Ch Down", "chevron.down", accessibility: "Channel down") { box.sendKey(KeyCode.channelDown) }
                        labeledButton("Guide", "tablecells") { box.sendKey(KeyCode.guide) }
                        labeledButton("Ch Up", "chevron.up", accessibility: "Channel up") { box.sendKey(KeyCode.channelUp) }
                    }
                }

                if !RoomStore.screenshotMode {
                    Text(Self.version)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity)
                }
            }
            .padding()
        }
        .safeAreaInset(edge: .top, spacing: 0) { deviceBar }
        .onAppear {
            ConnectionLog.add("room: \(room.name)")
            connectAll()
        }
        .onDisappear {
            tv.disconnect()
            box.disconnect()
        }
        .task(id: shouldWatchForTV) {
            guard shouldWatchForTV else { return }
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(10))
                if Task.isCancelled { return }
                await tv.quietCheck()
            }
        }
        .onChange(of: wifi.isOnWiFi) { _, on in
            ConnectionLog.add("iPhone Wi-Fi \(on ? "on" : "off")")
            guard on else { return }
            // Give the phone a moment to get its address back.
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
                if scenePhase == .active { connectAll() }
            }
        }
        .onChange(of: scenePhase) { _, phase in
            if phase != .inactive { ConnectionLog.add("app \(phase == .active ? "opened" : "in background")") }
            if phase == .active {
                connectAll()
            } else if phase == .background {
                tv.disconnect()
                box.disconnect()
            }
        }
        .sheet(isPresented: $showFind) {
            FindView(words: text.trimmingCharacters(in: .whitespacesAndNewlines),
                     boxConnected: box.isConnected, open: openFound)
        }
        .sheet(isPresented: $showPairing) {
            PairingView(host: room.directvHost) { box.connect() }
        }
    }

    /// Which build this is: git commit ("+" = uncommitted changes) and build time.
    private static let version: String = {
        let info = Bundle.main.infoDictionary
        let commit = info?["GitCommit"] as? String ?? "unknown"
        let time = info?["BuildTime"] as? String
        return "TV Remote app \(commit)" + (time.map { " · \($0)" } ?? "")
    }()

    // MARK: - Sections

    /// Pinned above the controls: which device they apply to, and whether each one is ready.
    private var deviceBar: some View {
        VStack(spacing: 8) {
            HStack(spacing: 4) {
                deviceSegment(.tv, connected: tv.isConnected, state: tvState)
                deviceSegment(.directv, connected: box.isConnected, state: boxState)
            }
            .padding(4)
            .background(Color("ButtonFill"), in: RoundedRectangle(cornerRadius: 18))

            if !targetConnected { actionRow }
        }
        .padding(.horizontal)
        .padding(.top, 4)
        .padding(.bottom, 8)
        .background(Color("AppBackground"))
    }

    private func deviceSegment(_ device: ControlTarget, connected: Bool, state: String) -> some View {
        let active = target == device
        return Button {
            haptic()
            note = nil
            target = device
        } label: {
            VStack(spacing: 3) {
                Text(device.rawValue)
                    .font(.headline)
                    .singleLineButton()
                HStack(spacing: 6) {
                    Circle()
                        .fill(connected ? Color.green : Color.orange)
                        .frame(width: 12, height: 12)
                        .overlay(Circle().stroke(Color.white, lineWidth: active ? 2 : 0))
                    Text(state).font(.footnote).singleLineButton()
                }
            }
            .foregroundStyle(active ? Color.white : Color.primary)
            .padding(.horizontal, 8)
            .padding(.top, 11)
            .padding(.bottom, 15)   // a little more below, for optical balance
            .frame(maxWidth: .infinity)
            .background(active ? Color("AccentFill") : Color.clear, in: RoundedRectangle(cornerRadius: 14))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)  // keeps the two segments identical
        .accessibilityLabel("\(device.rawValue), \(state)")
        .accessibilityAddTraits(active ? .isSelected : [])
    }

    /// What to do next. Only shown when the selected device isn't ready.
    private var actionRow: some View {
        HStack(spacing: 12) {
            Text(wifi.isOnWiFi ? (target == .tv ? tv.status : box.status)
                               : "Your iPhone isn't on Wi-Fi. Turn it on to reach the TV and box")
                .font(.footnote)
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity, alignment: .leading)
            if target == .directv, box.needsPairing, wifi.isOnWiFi {
                actionButton("Pair") { showPairing = true }
            }
            actionButton("Connect") { target == .tv ? tv.connect() : box.connect() }
        }
        .padding(.leading, 8)
    }

    private func actionButton(_ title: String, action: @escaping () -> Void) -> some View {
        Button {
            haptic()
            action()
        } label: {
            Text(title).font(.subheadline.weight(.semibold)).singleLineButton()
                .padding(.horizontal, 10)
                .frame(width: 100, height: 44)   // Pair and Connect match
        }
        .buttonStyle(SoftButtonStyle(shape: Capsule()))
        .fixedSize()
        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
    }

    /// A connected box proves the network works, so watch for the TV coming on.
    private var shouldWatchForTV: Bool {
        scenePhase == .active && wifi.isOnWiFi && box.isConnected && !tv.isConnected
    }

    private var targetConnected: Bool { target == .tv ? tv.isConnected : box.isConnected }

    private var tvState: String { shortState(tv.status, connected: tv.isConnected, needsPairing: false) }
    private var boxState: String { shortState(box.status, connected: box.isConnected, needsPairing: box.needsPairing) }

    /// One or two words that fit inside a segment.
    private func shortState(_ status: String, connected: Bool, needsPairing: Bool) -> String {
        if connected { return "Connected" }
        if !wifi.isOnWiFi { return "No Wi-Fi" }
        if status.hasPrefix("Connecting") { return "Connecting…" }
        if status.hasPrefix("Waiting for the TV") { return "Starting…" }
        if needsPairing { return "Not paired" }
        if status.hasPrefix("Tap Connect, then") || status.hasPrefix("TV said no") { return "Needs approval" }
        if status.hasPrefix("Add ") { return "No IP address" }
        if status == "Off" || status.hasPrefix("TV is off") { return "Off" }
        return "Not connected"
    }

    /// Opens streaming apps on the DirecTV box.
    private var appSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 10) {
                ForEach(BoxApp.all) { app in
                    Button {
                        haptic()
                        note = nil
                        openOnTV(app)
                    } label: {
                        AppIcon(app: app)
                            .frame(maxWidth: 72)
                            .frame(maxWidth: .infinity)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(IconButtonStyle())
                    .accessibilityLabel("Open \(app.name)")
                }
            }
            .dynamicTypeSize(...DynamicTypeSize.large)   // five equal buttons on one line
            .disabled(!box.isConnected)
            .opacity(box.isConnected ? 1 : 0.5)

            if box.isTurningOn {
                Text("Turning on…").font(.footnote).foregroundStyle(.secondary)
            } else if let name = box.openingApp {
                Text("Opening \(name)…").font(.footnote).foregroundStyle(.secondary)
            } else if let name = box.openFailed {
                Text("\(name) didn't open. Check that the box is on, then try again.")
                    .font(.footnote).foregroundStyle(Color("ErrorText"))
            }
        }
    }

    private var powerRow: some View {
        HStack {
            Button {
                haptic()
                turnOn()
            } label: {
                Label("On", systemImage: "power").singleLineButton().frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .tint(.green)

            Button {
                haptic()
                box.cancelPowerOn()
                tv.powerOff()
                DispatchQueue.main.asyncAfter(deadline: .now() + 1) { box.powerOff() }
            } label: {
                Label("Off", systemImage: "power").singleLineButton().frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .tint(.red)
        }
        .controlSize(.large)
    }

    private var textCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            if target == .directv {
                Picker("Search in", selection: $textMode) {
                    ForEach(TextMode.allCases) { Text($0.rawValue).tag($0) }
                }
                .pickerStyle(.segmented)
            }

            Text(textHint).font(.footnote).foregroundStyle(.secondary)

            HStack {
                TextField("Type or dictate", text: $text)
                    .textFieldStyle(.plain)
                    .focused($textFocused)
                    .padding(.leading, 10)
                    .padding(.trailing, text.isEmpty ? 10 : 36)
                    .padding(.vertical, 8)
                    .background(Color("FieldBackground"), in: RoundedRectangle(cornerRadius: 8))
                    .overlay(RoundedRectangle(cornerRadius: 8).stroke(Color.accentColor.opacity(0.25)))
                    .overlay(alignment: .trailing) {
                        if !text.isEmpty { clearButton }
                    }
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .submitLabel(isFinding ? .search : .send)
                    .onSubmit(sendText)
                Button(isFinding ? "Find" : "Send", action: sendText)
                    .singleLineButton()
                    .fixedSize()
                    .buttonStyle(.borderedProminent)
                    .tint(Color("AccentFill"))   // white text needs the darker teal
                    .disabled((box.isTyping && !isFinding) || text.isEmpty)
            }

            if box.isTyping {
                ProgressView("Searching on the TV…").font(.footnote)
            }
            if let reminder {
                Text(reminder).font(.footnote.weight(.semibold))
            }
            if let note {
                Text(note).font(.footnote).foregroundStyle(Color("ErrorText"))
            }
        }
        .padding()
        .background(Color("CardBackground"), in: RoundedRectangle(cornerRadius: 16))
    }

    /// Small icon with a 36×44 pt touch area. Opens the keyboard, ready for new text.
    private var clearButton: some View {
        Button {
            text = ""
            note = nil
            textFocused = true
        } label: {
            Image(systemName: "xmark.circle.fill")
                .font(.body)
                .foregroundStyle(.secondary)
                .frame(width: 36, height: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .dynamicTypeSize(...DynamicTypeSize.xLarge)
        .accessibilityLabel("Clear text")
    }

    /// Icon over a visible title. Equal width in a row; the title never wraps.
    private func labeledButton(_ title: String, _ icon: String, accessibility: String? = nil,
                               action: @escaping () -> Void) -> some View {
        Button {
            haptic()
            action()
        } label: {
            VStack(spacing: 4) {
                Image(systemName: icon).font(.body).frame(height: 20)
                Text(title).font(.footnote).singleLineButton()
            }
            .frame(maxWidth: .infinity, minHeight: 44, maxHeight: 44)
            .padding(.vertical, 7)
            .padding(.horizontal, 6)
        }
        .buttonStyle(SoftButtonStyle(shape: RoundedRectangle(cornerRadius: 12)))
        .dynamicTypeSize(...DynamicTypeSize.xLarge)  // keeps buttons in a row identical
        .accessibilityLabel(accessibility ?? title)
    }

    private var textHint: String {
        if target == .tv {
            return tv.imeActive ? "Samsung keyboard is open. Ready to type."
                                : "Apps built into the Samsung TV. Select a text box on the TV first."
        }
        switch textMode {
        case .find:
            return "Ratings, and where a movie or show is streaming."
        case .youTube:
            return "Send opens YouTube and searches for you."
        case .prime:
            return "Send opens Prime and searches for you."
        case .directv:
            return "Send leaves what you're watching, opens a new DirecTV search and types it for you."
        }
    }

    private var dpad: some View {
        VStack(spacing: 10) {
            roundButton("chevron.up", "Up", size: 64) { nav(.up) }
            HStack(spacing: 10) {
                roundButton("chevron.left", "Left", size: 64) { nav(.left) }
                Button {
                    haptic()
                    nav(.ok)
                } label: {
                    Text("OK").font(.title2.bold()).singleLineButton().frame(width: 80, height: 80)
                }
                .buttonStyle(.borderedProminent)
                .tint(Color("AccentFill"))
                .buttonBorderShape(.circle)
                roundButton("chevron.right", "Right", size: 64) { nav(.right) }
            }
            roundButton("chevron.down", "Down", size: 64) { nav(.down) }
        }
    }

    private var volumeRow: some View {
        HStack(spacing: 28) {
            roundButton("speaker.minus", "Volume down") {
                tv.isConnected ? tv.sendKey("KEY_VOLDOWN") : box.sendKey(KeyCode.volumeDown)
            }
            roundButton("speaker.slash", "Mute") {
                tv.isConnected ? tv.sendKey("KEY_MUTE") : box.sendKey(KeyCode.mute)
            }
            roundButton("speaker.plus", "Volume up") {
                tv.isConnected ? tv.sendKey("KEY_VOLUP") : box.sendKey(KeyCode.volumeUp)
            }
        }
    }

    private func roundButton(_ icon: String, _ label: String, size: CGFloat = 54,
                             action: @escaping () -> Void) -> some View {
        Button {
            haptic()
            action()
        } label: {
            Image(systemName: icon).font(.title3).frame(width: size + 14, height: size + 14)
        }
        .buttonStyle(SoftButtonStyle(shape: Circle()))
        .accessibilityLabel(label)
    }

    // MARK: - Actions

    /// Opens an app on the box and makes sure the TV shows it. If the box is asleep or the TV isn't
    /// connected (usually because it's off), On runs first; the TV then follows the box on (HDMI-CEC).
    private func openOnTV(_ app: BoxApp, link: String? = nil) {
        if tv.isConnected, !box.isAsleep {
            // The TV must already be on the DirecTV box's input. Switching it from here (the TV's
            // HDMI key) made DIRECTV take over at unpredictable times, so the app doesn't.
            box.open(app, link: link)
        } else if box.isTurningOn {
            box.openWhenReady(app, link: link)   // already turning on: just change the app
        } else {
            ConnectionLog.add("\(box.isAsleep ? "Box asleep" : "TV not connected"): turning on before opening \(app.name)")
            turnOn()
            box.openWhenReady(app, link: link)
        }
    }

    /// On: wakes the TV directly (Wake-on-LAN) when its address is known, and the box. Otherwise,
    /// or if the TV hasn't answered after 20 s, uses the box: waking it from sleep turns the TV
    /// on over HDMI-CEC (less reliable).
    private func turnOn() {
        let tvIsOff = !tv.isConnected
        if tvIsOff, tv.wakeOnLAN() {
            box.powerOn()
            tv.connectWhenOn()
            let started = Date()
            DispatchQueue.main.asyncAfter(deadline: .now() + 20) {
                // Skip it if the TV has answered at all: it's starting (it can take 20 s), and
                // putting the box to sleep would close the app that was just opened.
                guard !tv.isConnected, tv.lastAnswered < started else { return }
                Task {
                    if await tv.answers() {
                        ConnectionLog.add("TV is waking up: no need to go through the box")
                        return
                    }
                    guard !tv.isConnected, tv.lastAnswered < started else { return }
                    ConnectionLog.add("TV still off after Wake-on-LAN: trying through the box")
                    box.powerOn(tvIsOff: true)
                }
            }
        } else {
            box.powerOn(tvIsOff: tvIsOff)
            tv.connectWhenOn()
        }
    }

    private func connectAll() {
        tv.connectIfNeeded()
        box.connectIfNeeded()
    }

    private func nav(_ key: NavKey) {
        switch target {
        case .directv: box.sendKey(key.android)
        case .tv:
            tv.sendKey(key.samsung)
        }
    }

    private var isFinding: Bool { target == .directv && textMode == .find }

    /// YouTube and Prime can be given the title; in the others you search for it yourself.
    private func openFound(_ app: BoxApp, _ title: FoundTitle) {
        showFind = false
        switch app.package {
        case BoxApp.youTube.package: openOnTV(app, link: BoxApp.youTubeSearchLink(title.name))
        case BoxApp.prime.package: openOnTV(app, link: BoxApp.primeSearchLink(title.name))
        default:
            openOnTV(app)
            reminder = "Search \(app.name) for \u{201C}\(title.name)\u{201D}"
        }
    }

    private func sendText() {
        let value = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !value.isEmpty, isFinding || !(target == .directv && box.isTyping) else { return }
        note = nil
        reminder = nil
        if isFinding {
            textFocused = false
            showFind = true
            return
        }
        if target == .tv {
            if !tv.imeActive { note = "No Samsung keyboard open. Select a text box on the TV first." }
            tv.sendText(value)
            return
        }
        guard box.isConnected else {
            note = "DirecTV box isn't connected."
            return
        }
        switch textMode {
        case .find:
            break   // handled above
        case .youTube:
            openOnTV(.youTube, link: BoxApp.youTubeSearchLink(value))
        case .prime:
            openOnTV(.prime, link: BoxApp.primeSearchLink(value))
        case .directv:
            var keyboard = DirecTVKeyboard()   // Send always starts a new, empty search
            let plan = keyboard.plan(value)
            if !plan.keys.isEmpty {
                box.sendSteps(DirecTVKeyboard.openSearch
                    + plan.keys.map { KeyStep(code: $0, pause: typingInterval) })
            }
            if !plan.skipped.isEmpty {
                note = "Skipped \"\(String(plan.skipped))\". DirecTV search has only letters, numbers and spaces."
            }
        }
    }

    private func haptic() {
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
    }
}
