import SwiftUI
import UIKit

enum ControlTarget: String, CaseIterable, Identifiable {
    case directv = "DirecTV box"
    case tv = "Samsung TV"
    var id: Self { self }
}

enum TextMode: String, CaseIterable, Identifiable {
    case app = "Apps"
    case search = "DirecTV search"
    case samsung = "Samsung"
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

    @State private var target: ControlTarget = .directv
    @State private var textMode: TextMode = .app
    @State private var text = ""
    @State private var keyboard = DirecTVKeyboard()
    @State private var note: String?
    @State private var showPairing = false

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
                statusCard
                powerRow
                textCard

                Picker("Arrows control", selection: $target) {
                    ForEach(ControlTarget.allCases) { Text($0.rawValue).tag($0) }
                }
                .pickerStyle(.segmented)

                dpad

                HStack(spacing: 28) {
                    roundButton("arrow.uturn.backward", "Back") { nav(.back) }
                    roundButton("house", "Home") { nav(.home) }
                    roundButton("playpause", "Play/Pause") { box.sendKey(KeyCode.playPause) }
                }

                volumeRow

                if target == .directv {
                    HStack(spacing: 28) {
                        roundButton("chevron.up.2", "Channel up") { box.sendKey(KeyCode.channelUp) }
                        roundButton("list.bullet.rectangle", "Guide") { box.sendKey(KeyCode.guide) }
                        roundButton("chevron.down.2", "Channel down") { box.sendKey(KeyCode.channelDown) }
                    }
                }
            }
            .padding()
        }
        .onAppear(perform: connectAll)
        .onDisappear {
            tv.disconnect()
            box.disconnect()
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active {
                connectAll()
            } else if phase == .background {
                tv.disconnect()
                box.disconnect()
            }
        }
        .sheet(isPresented: $showPairing) {
            PairingView(host: room.directvHost) { box.connect() }
        }
    }

    // MARK: - Sections

    private var statusCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            statusRow(title: "Samsung TV", ok: tv.isConnected, detail: tv.status) {
                if !tv.isConnected { Button("Connect") { tv.connect() }.font(.footnote) }
            }
            statusRow(title: "DirecTV", ok: box.isConnected, detail: box.status) {
                if !box.isConnected {
                    HStack {
                        Button("Connect") { box.connect() }
                        if box.needsPairing { Button("Pair") { showPairing = true } }
                    }
                    .font(.footnote)
                }
            }
        }
        .padding()
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.thinMaterial, in: RoundedRectangle(cornerRadius: 16))
    }

    private func statusRow<Actions: View>(title: String, ok: Bool, detail: String,
                                          @ViewBuilder actions: () -> Actions) -> some View {
        HStack(alignment: .top) {
            Circle().fill(ok ? Color.green : Color.orange).frame(width: 10, height: 10).padding(.top, 5)
            VStack(alignment: .leading) {
                Text(title).font(.subheadline.bold())
                Text(detail).font(.caption).foregroundStyle(.secondary)
            }
            Spacer()
            actions()
        }
    }

    private var powerRow: some View {
        HStack {
            Button {
                haptic()
                box.sendKey(KeyCode.wakeUp)   // HDMI-CEC wakes the TV too
            } label: {
                Label("On", systemImage: "power").frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .tint(.green)

            Button {
                haptic()
                tv.sendKey("KEY_POWER")
                DispatchQueue.main.asyncAfter(deadline: .now() + 1) { box.sendKey(KeyCode.sleep) }
            } label: {
                Label("Off", systemImage: "power").frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .tint(.red)
        }
        .controlSize(.large)
    }

    private var textCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Picker("Send text to", selection: $textMode) {
                ForEach(TextMode.allCases) { Text($0.rawValue).tag($0) }
            }
            .pickerStyle(.segmented)

            Text(textHint).font(.footnote).foregroundStyle(.secondary)

            HStack {
                TextField("Type, or tap the keyboard's mic", text: $text)
                    .textFieldStyle(.roundedBorder)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .submitLabel(.send)
                    .onSubmit(sendText)
                Button("Send", action: sendText)
                    .buttonStyle(.borderedProminent)
                    .disabled(box.isTyping || text.isEmpty)
            }

            if textMode == .search {
                HStack {
                    Button("New search screen") { keyboard.reset() }
                    Spacer()
                    Button { box.sendKey(KeyCode.rewind) } label: { Label("Delete", systemImage: "delete.left") }
                    Button { box.sendKey(KeyCode.fastForward) } label: { Label("Space", systemImage: "space") }
                }
                .font(.footnote)
            }

            if box.isTyping {
                ProgressView("Typing on the TV…").font(.footnote)
            }
            if let note {
                Text(note).font(.footnote).foregroundStyle(.orange)
            }
        }
        .padding()
        .background(.thinMaterial, in: RoundedRectangle(cornerRadius: 16))
    }

    private var textHint: String {
        switch textMode {
        case .app:
            return "YouTube, Netflix and other apps on the DirecTV box. Select the app's search box first."
        case .search:
            return "Open DirecTV search first. The app types it on the on-screen keyboard for you."
        case .samsung:
            return tv.imeActive ? "Samsung keyboard is open. Ready to type."
                                : "Apps built into the Samsung TV. Select a text box on the TV first."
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
                    Text("OK").font(.title2.bold()).frame(width: 80, height: 80)
                }
                .buttonStyle(.borderedProminent)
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
            Image(systemName: icon).font(.title3).frame(width: size, height: size)
        }
        .buttonStyle(.bordered)
        .buttonBorderShape(.circle)
        .accessibilityLabel(label)
    }

    // MARK: - Actions

    private func connectAll() {
        tv.connect()
        box.connect()
    }

    private func nav(_ key: NavKey) {
        switch target {
        case .directv: box.sendKey(key.android)
        case .tv: tv.sendKey(key.samsung)
        }
    }

    private func sendText() {
        let value = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !value.isEmpty else { return }
        note = nil
        switch textMode {
        case .app:
            if !box.isConnected { note = "DirecTV box isn't connected." }
            box.sendText(value)
        case .search:
            if !box.isConnected { note = "DirecTV box isn't connected." }
            let plan = keyboard.plan(value)
            box.sendKeys(plan.keys, interval: typingInterval)
            if !plan.skipped.isEmpty {
                note = "Skipped \"\(String(plan.skipped))\". Only letters and spaces for now."
            }
        case .samsung:
            if !tv.imeActive { note = "No Samsung keyboard open. Select a text box on the TV first." }
            tv.sendText(value)
        }
        text = ""
    }

    private func haptic() {
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
    }
}
