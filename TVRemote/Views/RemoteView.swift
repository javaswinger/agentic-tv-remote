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
                deviceCard
                powerRow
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

    /// Segmented control: the highlighted device is the one the remote controls.
    private var deviceCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 4) {
                deviceSegment(.tv, connected: tv.isConnected)
                deviceSegment(.directv, connected: box.isConnected)
            }
            .padding(4)
            .background(Color(.tertiarySystemFill), in: RoundedRectangle(cornerRadius: 12))

            HStack(alignment: .firstTextBaseline) {
                Text(target == .tv ? tv.status : box.status)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Spacer()
                if target == .tv {
                    if !tv.isConnected { Button("Connect") { tv.connect() }.singleLineButton().fixedSize() }
                } else if !box.isConnected {
                    Button("Connect") { box.connect() }.singleLineButton().fixedSize()
                    if box.needsPairing { Button("Pair") { showPairing = true }.singleLineButton().fixedSize() }
                }
            }
            .font(.footnote)
        }
        .padding()
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.thinMaterial, in: RoundedRectangle(cornerRadius: 16))
    }

    private func deviceSegment(_ device: ControlTarget, connected: Bool) -> some View {
        let active = target == device
        return Button {
            haptic()
            note = nil
            target = device
        } label: {
            HStack(spacing: 8) {
                Circle().fill(connected ? Color.green : Color.orange).frame(width: 10, height: 10)
                Text(device.rawValue).font(.subheadline.weight(active ? .semibold : .regular))
                    .singleLineButton()
            }
            .foregroundStyle(active ? Color.white : Color.primary)
            .padding(.horizontal, 8)
            .frame(maxWidth: .infinity, minHeight: 40)
            .background(active ? Color.accentColor : Color.clear, in: RoundedRectangle(cornerRadius: 9))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(device.rawValue), \(connected ? "connected" : "not connected")")
        .accessibilityAddTraits(active ? .isSelected : [])
    }

    private var powerRow: some View {
        HStack {
            Button {
                haptic()
                box.powerOn()         // HDMI-CEC turns the TV on too
                tv.connectWhenOn()    // keep trying while the TV starts up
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
                Picker("Send text to", selection: $textMode) {
                    ForEach(TextMode.allCases) { Text($0.rawValue).tag($0) }
                }
                .pickerStyle(.segmented)
            }

            Text(textHint).font(.footnote).foregroundStyle(.secondary)

            HStack {
                TextField("Type, or tap the keyboard's mic", text: $text)
                    .textFieldStyle(.roundedBorder)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .submitLabel(.send)
                    .onSubmit(sendText)
                Button("Send", action: sendText)
                    .singleLineButton()
                    .fixedSize()
                    .buttonStyle(.borderedProminent)
                    .disabled(box.isTyping || text.isEmpty)
            }

            if target == .directv, textMode == .search {
                HStack(spacing: 8) {
                    labeledButton("New Search", "arrow.counterclockwise") { keyboard.reset() }
                    labeledButton("Delete", "delete.left") { box.sendKey(KeyCode.rewind) }
                    labeledButton("Space", "space") { box.sendKey(KeyCode.fastForward) }
                }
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
        }
        .buttonStyle(.bordered)
        .buttonBorderShape(.roundedRectangle(radius: 12))
        .dynamicTypeSize(...DynamicTypeSize.xLarge)  // keeps buttons in a row identical
        .accessibilityLabel(accessibility ?? title)
    }

    private var textHint: String {
        if target == .tv {
            return tv.imeActive ? "Samsung keyboard is open. Ready to type."
                                : "Apps built into the Samsung TV. Select a text box on the TV first."
        }
        switch textMode {
        case .app:
            return "YouTube, Netflix and other apps on the DirecTV box. Select the app's search box first."
        case .search:
            return "Open DirecTV search first. The app types it on the on-screen keyboard for you."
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
        if target == .tv {
            if !tv.imeActive { note = "No Samsung keyboard open. Select a text box on the TV first." }
            tv.sendText(value)
            text = ""
            return
        }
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
        }
        text = ""
    }

    private func haptic() {
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
    }
}
