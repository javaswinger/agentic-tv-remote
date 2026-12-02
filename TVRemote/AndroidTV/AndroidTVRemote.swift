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
    @Published var status = "Not connected" {
        didSet { if status != oldValue { log("status: \(status)") } }
    }
    @Published var isConnected = false
    @Published var needsPairing = false
    @Published var isTyping = false
    /// Name of the app being opened, until the box reports it's in front.
    @Published var openingApp: String?
    /// Set when an app didn't open.
    @Published var openFailed: String?

    let host: String
    let port: UInt16

    /// Multiplies the waits below (not the 8 s connection timeout). Tests shorten it; the app
    /// never changes it.
    static var timeScale: TimeInterval = 1
    private static func scaled(_ seconds: TimeInterval) -> TimeInterval { seconds * timeScale }

    private var connection: FramedTLSConnection?

    /// Whether the box says it's on (nil = it hasn't told us).
    private var isOn: Bool?
    /// The box said it's asleep (it ignores app links then).
    var isAsleep: Bool { isOn == false }
    /// Connection attempts left for a pending power-on (0 = none pending).
    private var powerOnAttempts = 0
    private var powerOnID = 0
    private var cycleIfAwake = false
    private var pendingOpen: (app: BoxApp, link: String?)?
    private var waitingToOpen = false
    /// On is running for an app that was tapped; shown as "Turning on…".
    @Published private(set) var isTurningOn = false
    /// True while On is still pressing keys; apps are opened after it finishes.
    private(set) var isWaking = false
    private var typingID = 0
    private var currentPackage: String?
    private var lastHeard = Date()
    /// The box pings every 5 s, so this much silence means the connection is dead.
    private static let silenceLimit: TimeInterval = 15
    private var openingPackage: String?
    private var openID = 0
    private var connectedAt: Date?
    /// Changes with every open or button press, so a pending OK or re-open from earlier is dropped.
    private var actionID = 0
    /// When the TV switches to the box (HDMI key or turning on), the box tells DIRECTV over
    /// HDMI-CEC and it takes over a few seconds later. Until then, the app opens its app again.
    private var reopen: (app: BoxApp, link: String?, until: Date, triesLeft: Int, id: Int)?
    private static let directvPackage = "com.att.tv.openvideo"
    private static let systemUIPackage = "com.android.systemui"
    private static let screensaverPackage = "com.glance.tv.directv"

    /// The box is showing its screensaver: nobody has used it for a while, and it can ignore
    /// app links until it's woken.
    var isIdle: Bool { currentPackage == Self.screensaverPackage }
    /// Seconds after the app appears before pressing OK (see BoxApp.pressOKAfterOpening).
    private static let okDelay: TimeInterval = 5

    /// PING | KEY | IME | POWER | VOLUME | APP_LINK
    private static let features = 1 | 2 | 4 | 32 | 64 | 512

    init(host: String, port: UInt16 = 6466) {
        self.host = host
        self.port = port
    }

    private func log(_ text: String) { ConnectionLog.add("Box \(text)") }

    func connect() {
        guard !host.isEmpty else {
            status = "Add the DirecTV box's IP in Settings"
            return
        }
        log("connect")
        connection?.close()
        isConnected = false
        isOn = nil
        currentPackage = nil
        status = "Connecting…"
        let conn = FramedTLSConnection(host: host, port: port, identity: ClientIdentity.identity)
        conn.onMessage = { [weak self] in self?.handle($0) }
        conn.onClosed = { [weak self, weak conn] in
            guard let self, let conn else { return }
            self.log("closed: \($0 ?? "no error"), was connected: \(self.isConnected), handshake done: \(conn.becameReady), certificate refused: \(conn.tlsFailed)")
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
            self.log("no answer in 8 s")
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
        log("disconnect")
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
    /// - Parameter tvIsOff: the TV can't be reached. If the box is already awake, waking it does
    ///   nothing for the TV, so it's put to sleep briefly: waking from sleep makes the TV come on.
    func powerOn(tvIsOff: Bool = false) {
        actionID += 1
        reopen = nil   // a new request: stop watching for the last app
        cycleIfAwake = tvIsOff
        log("power on\(tvIsOff ? " (TV is off)" : "")")
        powerOnID += 1
        powerOnAttempts = 4
        connect()
    }

    func powerOff() {
        log("sleep")
        cancelPowerOn()
        sendKey(KeyCode.sleep)
    }

    func cancelPowerOn() {
        reopen = nil
        pendingOpen = nil
        isWaking = false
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
        DispatchQueue.main.asyncAfter(deadline: .now() + Self.scaled(2)) { [weak self] in
            guard let self, self.powerOnID == id, !self.isConnected else { return }
            self.connect()
        }
    }

    /// Runs once the new session is live.
    private func wake() {
        powerOnAttempts = 0
        let id = powerOnID
        isWaking = true
        // Let the box report whether it's on before pressing anything.
        DispatchQueue.main.asyncAfter(deadline: .now() + Self.scaled(0.7)) { [weak self] in
            guard let self, self.powerOnID == id else { return self?.endWaking() ?? () }
            let wasOff = self.isOn == false
            if self.cycleIfAwake {
                // Waking from sleep is what turns the TV on; this sequence did it reliably,
                // whether the box was awake or asleep (sleep does nothing to a sleeping box).
                self.log("TV is off: sleep, then wake, to turn the TV on")
                self.press(KeyCode.sleep)
                self.after(4, id) { self.press(KeyCode.wakeUp) }
                self.after(7, id) { self.press(KeyCode.home) }
                self.after(7.5, id) { self.endWaking() }
                return
            }
            self.press(KeyCode.wakeUp)
            guard wasOff else { return self.endWaking() }
            // POWER is a toggle, so only use it if the box still says it's off.
            self.after(2, id) { if self.isOn == false { self.press(KeyCode.power) } }
            self.after(4, id) { self.press(KeyCode.home) }   // a key press prompts CEC to turn on the TV
            self.after(4.5, id) { self.endWaking() }
        }
    }

    private func after(_ seconds: TimeInterval, _ id: Int, _ action: @escaping () -> Void) {
        DispatchQueue.main.asyncAfter(deadline: .now() + Self.scaled(seconds)) { [weak self] in
            guard let self else { return }
            guard self.powerOnID == id else { return self.endWaking() }
            action()
        }
    }

    private func endWaking() {
        isWaking = false
    }

    /// A single press. Stops any typing in progress, whose presses would now land in the wrong place.
    func sendKey(_ code: Int) {
        stopTyping()
        actionID += 1
        reopen = nil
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
            DispatchQueue.main.asyncAfter(deadline: .now() + Self.scaled(time)) { [weak self] in
                guard let self, self.typingID == id else { return }
                // Never finish on a new connection: the TV has moved on.
                guard self.isConnected, self.connection === session else { return self.stopTyping() }
                self.press(step.code)
            }
            time += step.pause
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + Self.scaled(time)) { [weak self] in
            guard let self, self.typingID == id else { return }
            self.isTyping = false
        }
    }

    /// Opens an app on the box and waits for the box to report it's in front.
    func open(_ app: BoxApp, link: String? = nil) {
        guard isConnected else { return }
        if link == nil, currentPackage == app.package {
            // Already open. A second link can bring up Hulu's error again, and its OK would
            // then select whatever is highlighted.
            return log("\(app.name) is already open")
        }
        actionID += 1
        reopen = (app, link, Date().addingTimeInterval(Self.scaled(25)), 2, actionID)
        start(app, link: link)
    }

    private func start(_ app: BoxApp, link: String?) {
        stopTyping()
        openFailed = nil
        openID += 1
        let id = openID
        if currentPackage != app.package {
            openingApp = app.name
            openingPackage = app.package
            DispatchQueue.main.asyncAfter(deadline: .now() + Self.scaled(10)) { [weak self] in
                guard let self, self.openID == id, self.openingApp != nil else { return }
                self.finishOpening(failed: app.name)
            }
        }
        if app.pressOKAfterOpening { pressOK(in: app, action: actionID) }
        log("open \(app.name)\(link == nil ? "" : " with a search")\(currentPackage == app.package ? " (already in front)" : "")")
        let sendLink: () -> Void = { [weak self] in
            self?.send { w in w.message(90) { l in l.string(1, link ?? app.link) } }   // remote_app_link_launch_request
        }
        if isIdle || isAsleep {
            // The screensaver is the box on its way to sleep: Wake alone didn't bring it back, and
            // it ignored app links. Home did, so press both and wait for the screensaver to go.
            log("\(isIdle ? "screensaver showing" : "box asleep"): Wake and Home first")
            press(KeyCode.wakeUp)
            let action = actionID
            DispatchQueue.main.asyncAfter(deadline: .now() + Self.scaled(0.8)) { [weak self] in
                guard let self, self.actionID == action else { return }
                self.press(KeyCode.home)
                self.whenAwake(action: action, waited: 0, then: sendLink)
            }
        } else {
            sendLink()
        }
    }

    /// Once the app is in front, presses OK to close its error message.
    private func pressOK(in app: BoxApp, action: Int, waited: TimeInterval = 0) {
        DispatchQueue.main.asyncAfter(deadline: .now() + Self.scaled(0.5)) { [weak self] in
            guard let self, self.actionID == action, waited < 15 else { return }
            if self.currentPackage == app.package, self.openingPackage == nil {
                DispatchQueue.main.asyncAfter(deadline: .now() + Self.scaled(Self.okDelay)) { [weak self] in
                    guard let self, self.actionID == action, self.currentPackage == app.package, !self.isTyping else { return }
                    self.log("OK to close \(app.name)'s message")
                    self.press(KeyCode.center)
                }
            } else {
                self.pressOK(in: app, action: action, waited: waited + 0.5)
            }
        }
    }

    /// Runs `then` once the box is awake and off its screensaver (up to 10 s).
    private func whenAwake(action: Int, waited: TimeInterval, then: @escaping () -> Void) {
        DispatchQueue.main.asyncAfter(deadline: .now() + Self.scaled(0.5)) { [weak self] in
            guard let self, self.actionID == action else { return }
            if !self.isIdle, !self.isAsleep {
                // Let the home screen settle, so it doesn't replace the app we open.
                DispatchQueue.main.asyncAfter(deadline: .now() + Self.scaled(1.5)) { [weak self] in
                    guard self?.actionID == action else { return }
                    then()
                }
            } else if waited < 10 {
                self.whenAwake(action: action, waited: waited + 0.5, then: then)
            } else {
                self.log("box still idle after Wake and Home; opening anyway")
                then()
            }
        }
    }

    /// DIRECTV came to the front soon after we opened an app: open it again.
    private func reopenIfTakenOver(_ package: String) {
        guard let r = reopen, r.id == actionID else { return }
        guard Date() < r.until else {
            reopen = nil
            return
        }
        if package == Self.systemUIPackage {
            // Sometimes the takeover shows only as the box's own pop-up. Act if nothing replaces it.
            DispatchQueue.main.asyncAfter(deadline: .now() + Self.scaled(3)) { [weak self] in
                guard let self, self.currentPackage == Self.systemUIPackage else { return }
                self.reopenIfTakenOver(Self.directvPackage)
            }
            return
        }
        guard package == Self.directvPackage else { return }
        guard r.triesLeft > 0 else {
            log("DIRECTV took over again; leaving it")
            reopen = nil
            return
        }
        reopen = (r.app, r.link, r.until, r.triesLeft - 1, r.id)
        log("DIRECTV took over; opening \(r.app.name) again")
        DispatchQueue.main.asyncAfter(deadline: .now() + Self.scaled(1)) { [weak self] in
            guard let self, self.reopen?.id == r.id, self.isConnected else { return }
            self.start(r.app, link: r.link)
        }
    }

    /// Opens the app once On has finished. A later call replaces the app (the last tap wins).
    func openWhenReady(_ app: BoxApp, link: String? = nil) {
        pendingOpen = (app, link)
        isTurningOn = true
        guard !waitingToOpen else { return log("turning on already; will open \(app.name) instead") }
        waitingToOpen = true
        waitToOpen(waited: 0)
    }

    private func waitToOpen(waited: TimeInterval) {
        DispatchQueue.main.asyncAfter(deadline: .now() + Self.scaled(0.5)) { [weak self] in
            guard let self, let pending = self.pendingOpen else {
                self?.waitingToOpen = false
                self?.isTurningOn = false
                return
            }
            if self.isConnected, !self.isWaking, !self.isAsleep,
               let since = self.connectedAt, Date().timeIntervalSince(since) >= Self.scaled(3) {
                self.waitingToOpen = false
                self.isTurningOn = false
                self.pendingOpen = nil
                self.open(pending.app, link: pending.link)
            } else if waited < 30 {
                self.waitToOpen(waited: waited + 0.5)
            } else {
                self.log("gave up waiting to open \(pending.app.name)")
                self.waitingToOpen = false
                self.isTurningOn = false
                self.pendingOpen = nil
                self.openFailed = pending.app.name
            }
        }
    }

    private func finishOpening(failed name: String? = nil) {
        if let name { log("\(name) didn't open") }
        openID += 1
        openingApp = nil
        openingPackage = nil
        openFailed = name
    }

    private func stopTyping() {
        typingID += 1
        if isTyping { isTyping = false }
    }

    // MARK: - Protocol

    private func send(_ build: (inout ProtoWriter) -> Void) {
        var w = ProtoWriter()
        build(&w)
        connection?.send(w.out)
    }

    /// Reconnects if the box goes silent without closing the connection.
    private func watchForSilence(on conn: FramedTLSConnection?) {
        DispatchQueue.main.asyncAfter(deadline: .now() + Self.scaled(5)) { [weak self, weak conn] in
            guard let self, let conn, conn === self.connection, self.isConnected else { return }
            if Date().timeIntervalSince(self.lastHeard) > Self.scaled(Self.silenceLimit) {
                self.log("silent for \(Int(Self.silenceLimit)) s, reconnecting")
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
            if !isConnected {
                watchForSilence(on: connection)
                connectedAt = Date()
            }
            isConnected = true
            needsPairing = false
            status = "Connected"
            if powerOnAttempts > 0 { wake() }
        } else if let start = m.message(40) {           // remote_start: is the box on?
            isOn = (start.int(1) ?? 0) != 0
            log("reports it's \(isOn == true ? "on" : "asleep")")
        } else if let ping = m.message(8) {             // remote_ping_request
            let value = ping.int(1) ?? 0
            send { w in w.message(9) { p in p.int(1, value) } }
        } else if let inject = m.message(20) {          // remote_ime_key_inject: the app in front
            if let package = inject.message(1)?.string(12) {
                if package != currentPackage { log("in front: \(package)") }
                currentPackage = package
                reopenIfTakenOver(package)
                if package == openingPackage { finishOpening() }
            }
        } else if m.has(3) {                            // remote_error
            log("error from the box")
            status = "The DirecTV box reported an error"
        }
    }
}
