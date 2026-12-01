import Foundation

/// Android key codes used by the Gemini Air.
enum KeyCode {
    static let home = 3
    static let back = 4
    static let up = 19
    static let down = 20
    static let left = 21
    static let right = 22
    static let center = 23
    static let volumeUp = 24
    static let volumeDown = 25
    static let power = 26
    static let enter = 66
    static let playPause = 85
    static let rewind = 89        // DirecTV search: delete
    static let fastForward = 90   // DirecTV search: space
    static let mute = 164
    static let channelUp = 166
    static let channelDown = 167
    static let guide = 172
    static let sleep = 223
    static let wakeUp = 224
}

/// A key press and the wait after it.
struct KeyStep {
    let code: Int
    let pause: TimeInterval
}

/// Remote control for the DirecTV Gemini Air (Android TV remote protocol, port 6466).
final class AndroidTVRemote: ObservableObject {
    @Published var status = "Not connected"
    @Published var isConnected = false
    @Published var needsPairing = false
    @Published var isTyping = false
    /// Name of the app being opened, until the box reports it's in front.
    @Published var openingApp: String?
    /// Set when an app didn't open.
    @Published var openFailed: String?

    let host: String

    private var connection: FramedTLSConnection?
    private var imeCounter = 0
    private var fieldCounter = 0
    private var hasImeCounter = false
    private var hasFieldCounter = false

    /// Whether the box says it's on (nil = it hasn't told us).
    private var isOn: Bool?
    /// Connection attempts left for a pending power-on (0 = none pending).
    private var powerOnAttempts = 0
    private var powerOnID = 0
    private var typingID = 0
    private var currentPackage: String?
    private var lastHeard = Date()
    /// The box pings every 5 s, so this much silence means the connection is dead.
    private static let silenceLimit: TimeInterval = 15
    private var openingPackage: String?
    private var openID = 0

    /// PING | KEY | IME | POWER | VOLUME | APP_LINK
    private static let features = 1 | 2 | 4 | 32 | 64 | 512

    init(host: String) {
        self.host = host
    }

    func connect() {
        guard !host.isEmpty else {
            status = "Add the DirecTV box's IP in Settings"
            return
        }
        connection?.close()
        isConnected = false
        isOn = nil
        currentPackage = nil
        status = "Connecting…"
        let conn = FramedTLSConnection(host: host, port: 6466, identity: ClientIdentity.identity)
        conn.onMessage = { [weak self] in self?.handle($0) }
        conn.onClosed = { [weak self, weak conn] _ in
            guard let self, let conn else { return }
            if self.isConnected {
                self.status = "Disconnected"
            } else if conn.becameReady || conn.tlsFailed {
                // Reachable, but it dropped us before the remote session started.
                self.needsPairing = true
                self.status = "Not paired yet. Tap Pair"
            } else {
                self.needsPairing = false
                self.status = "Can't reach the DirecTV box. Check that it's plugged in, then tap Connect"
            }
            let failedApp = self.openingApp
            self.isConnected = false
            self.connection = nil
            self.currentPackage = nil
            if let failedApp {
                // The box drops the connection when it rejects a link.
                self.finishOpening(failed: failedApp)
                self.connect()
                return
            }
            self.retryPowerOn()
        }
        connection = conn
        conn.start()

        DispatchQueue.main.asyncAfter(deadline: .now() + 8) { [weak self, weak conn] in
            guard let self, let conn, conn === self.connection, !self.isConnected else { return }
            conn.close()
            self.connection = nil
            self.status = "The DirecTV box didn't respond. Tap On, or Connect to retry"
            self.retryPowerOn()
        }
    }

    /// For app launch and return: leaves a working or in-progress connection alone.
    func connectIfNeeded() {
        if connection == nil { connect() }
    }

    func disconnect() {
        cancelPowerOn()
        stopTyping()
        finishOpening()
        currentPackage = nil
        connection?.close()
        connection = nil
        isConnected = false
        status = "Not connected"
    }

    // MARK: - Power

    /// Wakes the box. Always reconnects first: a session from before it slept may be dead.
    func powerOn() {
        powerOnID += 1
        powerOnAttempts = 4
        connect()
    }

    func powerOff() {
        cancelPowerOn()
        sendKey(KeyCode.sleep)
    }

    func cancelPowerOn() {
        powerOnID += 1
        powerOnAttempts = 0
    }

    private func retryPowerOn() {
        guard powerOnAttempts > 1, !needsPairing else {
            powerOnAttempts = 0
            return
        }
        powerOnAttempts -= 1
        let id = powerOnID
        DispatchQueue.main.asyncAfter(deadline: .now() + 2) { [weak self] in
            guard let self, self.powerOnID == id, !self.isConnected else { return }
            self.connect()
        }
    }

    /// Runs once the new session is live.
    private func wake() {
        powerOnAttempts = 0
        let id = powerOnID
        // Let the box report whether it's on before pressing anything.
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.7) { [weak self] in
            guard let self, self.powerOnID == id else { return }
            let wasOff = self.isOn == false
            self.sendKey(KeyCode.wakeUp)
            guard wasOff else { return }
            DispatchQueue.main.asyncAfter(deadline: .now() + 2) { [weak self] in
                guard let self, self.powerOnID == id else { return }
                // POWER is a toggle, so only use it if the box still says it's off.
                if self.isOn == false { self.sendKey(KeyCode.power) }
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 4) { [weak self] in
                guard let self, self.powerOnID == id else { return }
                self.sendKey(KeyCode.home)   // a key press prompts CEC to turn on the TV
            }
        }
    }

    /// A single press. Stops any typing in progress, whose presses would now land in the wrong place.
    func sendKey(_ code: Int) {
        stopTyping()
        press(code)
    }

    private func press(_ code: Int) {
        guard isConnected else { return }
        send { w in
            w.message(10) { k in      // remote_key_inject
                k.int(1, code)
                k.int(2, 3)           // SHORT press
            }
        }
    }

    /// Presses keys one after another (used for DirecTV's on-screen keyboard).
    func sendSteps(_ steps: [KeyStep]) {
        guard isConnected, !steps.isEmpty else { return }
        typingID += 1
        isTyping = true
        let id = typingID
        let session = connection
        var time: TimeInterval = 0
        for step in steps {
            DispatchQueue.main.asyncAfter(deadline: .now() + time) { [weak self] in
                guard let self, self.typingID == id else { return }
                // Never finish on a new connection: the TV has moved on.
                guard self.isConnected, self.connection === session else { return self.stopTyping() }
                self.press(step.code)
            }
            time += step.pause
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + time) { [weak self] in
            guard let self, self.typingID == id else { return }
            self.isTyping = false
        }
    }

    /// Opens an app on the box and waits for the box to report it's in front.
    func open(_ app: BoxApp) {
        guard isConnected else { return }
        stopTyping()
        openFailed = nil
        openID += 1
        let id = openID
        if currentPackage != app.package {
            openingApp = app.name
            openingPackage = app.package
            DispatchQueue.main.asyncAfter(deadline: .now() + 10) { [weak self] in
                guard let self, self.openID == id, self.openingApp != nil else { return }
                self.finishOpening(failed: app.name)
            }
        }
        send { w in w.message(90) { l in l.string(1, app.link) } }   // remote_app_link_launch_request
    }

    private func finishOpening(failed name: String? = nil) {
        openID += 1
        openingApp = nil
        openingPackage = nil
        openFailed = name
    }

    private func stopTyping() {
        typingID += 1
        if isTyping { isTyping = false }
    }

    /// Replaces the text in the focused text box (works in apps that use the
    /// standard Android keyboard, e.g. YouTube — not DirecTV's own search).
    func sendText(_ text: String) {
        guard isConnected else { return }
        let ime = imeCounter
        let field = fieldCounter
        let length = text.unicodeScalars.count
        send { w in
            w.message(21) { b in      // remote_ime_batch_edit
                b.int(1, ime)
                b.int(2, field)
                b.message(3) { e in   // edit_info
                    e.int(1, 1)       // insert
                    e.message(2) { o in
                        o.int(1, length)
                        o.int(2, length)
                        o.string(3, text)
                    }
                }
            }
        }
    }

    // MARK: - Protocol

    private func send(_ build: (inout ProtoWriter) -> Void) {
        var w = ProtoWriter()
        build(&w)
        connection?.send(w.out)
    }

    /// Reconnects if the box goes silent without closing the connection.
    private func watchForSilence(on conn: FramedTLSConnection?) {
        DispatchQueue.main.asyncAfter(deadline: .now() + 5) { [weak self, weak conn] in
            guard let self, let conn, conn === self.connection, self.isConnected else { return }
            if Date().timeIntervalSince(self.lastHeard) > Self.silenceLimit {
                self.connect()
            } else {
                self.watchForSilence(on: conn)
            }
        }
    }

    private func handle(_ m: ProtoMessage) {
        lastHeard = Date()
        if m.has(1) {                                   // remote_configure
            send { w in
                w.message(1) { c in
                    c.int(1, Self.features)
                    c.message(2) { d in
                        d.int(3, 1)
                        d.string(4, "1")
                        d.string(5, "atvremote")
                        d.string(6, "1.0.0")
                    }
                }
            }
        } else if m.has(2) {                            // remote_set_active
            send { w in w.message(2) { a in a.int(1, Self.features) } }
            if !isConnected { watchForSilence(on: connection) }
            isConnected = true
            needsPairing = false
            status = "Connected"
            if powerOnAttempts > 0 { wake() }
        } else if let start = m.message(40) {           // remote_start: is the box on?
            isOn = (start.int(1) ?? 0) != 0
        } else if let ping = m.message(8) {             // remote_ping_request
            let value = ping.int(1) ?? 0
            send { w in w.message(9) { p in p.int(1, value) } }
        } else if let inject = m.message(20) {          // remote_ime_key_inject
            if let package = inject.message(1)?.string(12) {
                currentPackage = package
                if package == openingPackage { finishOpening() }
            }
            imeCounter = inject.message(1)?.int(1) ?? 0
            fieldCounter = inject.message(2)?.int(1) ?? 0
            hasImeCounter = imeCounter != 0
            hasFieldCounter = fieldCounter != 0
        } else if let show = m.message(22) {            // remote_ime_show_request
            if let field = show.message(2) {
                fieldCounter = field.int(1) ?? 0
                hasFieldCounter = true
            }
        } else if let edit = m.message(21) {            // remote_ime_batch_edit
            if !hasImeCounter { imeCounter = edit.int(1) ?? 0 }
            if !hasFieldCounter { fieldCounter = edit.int(2) ?? 0 }
        } else if m.has(3) {                            // remote_error
            status = "The DirecTV box reported an error"
        }
    }
}
