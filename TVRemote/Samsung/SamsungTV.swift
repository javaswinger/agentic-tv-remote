import Foundation
import Network

/// Samsung Tizen TV remote over the local WebSocket API (wss://TV:8002).
/// The first connection shows an "Allow?" prompt on the TV; the token it returns is saved.
final class SamsungTV: NSObject, ObservableObject, URLSessionWebSocketDelegate {
    @Published var status = "Not connected" {
        didSet { if status != oldValue { log("status: \(status)") } }
    }
    @Published var isConnected = false
    /// When the TV last accepted a connection: it was on, or nearly.
    private(set) var lastAnswered = Date.distantPast
    /// True while a Samsung app has its on-screen keyboard open.
    @Published var imeActive = false

    let host: String

    private var session: URLSession?
    private var socket: URLSessionWebSocketTask?
    private var reconnectID = 0
    /// Tries left while waiting for the TV to start after On (0 = not waiting).
    private var attemptsLeft = 0
    /// No automatic checks until then (a TV that was just turned off may still answer).
    private var quietUntil = Date.distantPast
    private static let probeSession: URLSession = {
        let c = URLSessionConfiguration.ephemeral
        c.timeoutIntervalForRequest = 4
        c.requestCachePolicy = .reloadIgnoringLocalCacheData
        return URLSession(configuration: c)
    }()
    /// The TV accepted the socket (it may still be showing its Allow prompt).
    private var socketOpened = false
    /// A TV that's off never answers, so give up long before the system's 60 s default.
    private static let openTimeout: TimeInterval = 6
    /// The TV answered but didn't accept this phone. Connecting again would show its Allow prompt
    /// again, so nothing automatic does until the user taps Connect or On. Kept per TV while the
    /// app runs, so switching rooms doesn't ask again either.
    private static var hostsNeedingApproval: Set<String> = []
    private var needsApproval: Bool {
        get { Self.hostsNeedingApproval.contains(host) }
        set {
            if newValue {
                Self.hostsNeedingApproval.insert(host)
            } else {
                Self.hostsNeedingApproval.remove(host)
                unexplainedDrops = 0
            }
        }
    }
    /// Times the TV accepted the connection, then dropped it without a reason.
    private var unexplainedDrops = 0
    private var openedAt: Date?
    /// Open this long without connecting means the TV was waiting for an answer.
    private var waitedForAnswer: Bool {
        guard !isConnected, let openedAt else { return false }
        return Date().timeIntervalSince(openedAt) >= 3
    }
    private static let approvalMessage = "Tap Connect, then choose Allow on the TV"
    private var macKey: String { "samsungMac.\(host)" }
    /// Known once the TV has been reached while on; needed for Wake-on-LAN.
    var canWake: Bool { UserDefaults.standard.string(forKey: macKey) != nil }
    private var tokenKey: String { "samsungToken.\(host)" }

    private let wsPort: Int
    private let httpPort: Int

    init(host: String, wsPort: Int = 8002, httpPort: Int = 8001) {
        self.host = host
        self.wsPort = wsPort
        self.httpPort = httpPort
        super.init()
    }

    private func log(_ text: String) { ConnectionLog.add("TV \(text)") }

    /// For the Connect button: may show the TV's Allow prompt.
    func connect() {
        log("connect (button)")
        needsApproval = false
        startConnecting()
    }

    private func startConnecting() {
        if attemptsLeft > 0 {
            // Still starting up: try now, but keep the automatic retries going.
            if !socketOpened { openSocket() }
        } else {
            reconnectID += 1
            openSocket()
        }
    }

    /// For app launch and return: leaves a working or in-progress connection alone.
    func connectIfNeeded() {
        guard socket == nil else { return }
        if needsApproval {
            status = Self.approvalMessage
        } else {
            startConnecting()
        }
    }

    private func openSocket() {
        guard !host.isEmpty else {
            status = "Add the TV's IP in Settings"
            return
        }
        closeSocket()

        var c = URLComponents()
        c.scheme = "wss"
        c.host = host
        c.port = wsPort
        c.path = "/api/v2/channels/samsung.remote.control"
        var query = [URLQueryItem(name: "name", value: Data("iPhone Remote".utf8).base64EncodedString())]
        if let token = UserDefaults.standard.string(forKey: tokenKey) {
            query.append(URLQueryItem(name: "token", value: token))
        }
        c.queryItems = query
        guard let url = c.url else { return }
        log("opening connection (approval saved: \(query.count > 1 ? "yes" : "no"), waiting for start: \(attemptsLeft > 0))")

        let s = URLSession(configuration: .default, delegate: self, delegateQueue: .main)
        let ws = s.webSocketTask(with: url)
        session = s
        socket = ws
        status = attemptsLeft > 0 ? "Waiting for the TV to start…" : "Connecting…"
        ws.resume()
        receive(on: ws)

        DispatchQueue.main.asyncAfter(deadline: .now() + Self.openTimeout) { [weak self, weak ws] in
            guard let self, let ws, ws === self.socket, !self.socketOpened else { return }
            self.log("no answer in \(Int(Self.openTimeout)) s")
            self.closeSocket()
            self.showUnavailable("TV is off or not on the network. Tap On, or Connect to retry")
        }
    }

    func disconnect() {
        log("disconnect\(waitedForAnswer ? " while waiting for an answer" : "")")
        if waitedForAnswer { needsApproval = true }   // left while the Allow prompt was up
        reconnectID += 1
        attemptsLeft = 0
        closeSocket()
        status = "Not connected"   // needsApproval is kept, so coming back doesn't ask again
    }

    /// Turns the TV off. Its network goes down too, so drop the connection afterwards.
    func powerOff() {
        reconnectID += 1
        attemptsLeft = 0
        guard isConnected else { return }
        log("power off")
        sendKey("KEY_POWER")
        quietUntil = Date().addingTimeInterval(180)
        let id = reconnectID
        DispatchQueue.main.asyncAfter(deadline: .now() + 1) { [weak self] in
            guard let self, self.reconnectID == id else { return }
            self.closeSocket()
            self.status = "Off"
        }
    }

    /// Keeps trying to connect while the TV starts up (about 90 seconds).
    func connectWhenOn(attempts: Int = 13) {
        log("waiting for the TV to start (On)")
        quietUntil = .distantPast
        needsApproval = false
        reconnectID += 1
        tryConnect(attempts: attempts, id: reconnectID)
    }

    /// Connects if the TV has come on by itself. Leaves the status alone until the TV answers.
    /// Reads the TV's network (MAC) address from its info page and keeps it on this phone.
    @MainActor private func saveMAC() async {
        guard let url = URL(string: "http://\(host):\(httpPort)/api/v2/"),
              let (data, _) = try? await Self.probeSession.data(from: url),
              let info = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any],
              let mac = (info["device"] as? [String: Any])?["wifiMac"] as? String,
              Self.macBytes(mac) != nil else { return }
        UserDefaults.standard.set(mac, forKey: macKey)
        log("saved its network address for Wake-on-LAN")
    }

    private static func macBytes(_ mac: String) -> [UInt8]? {
        let parts = mac.split(whereSeparator: { $0 == ":" || $0 == "-" }).compactMap { UInt8($0, radix: 16) }
        return parts.count == 6 ? parts : nil
    }

    /// Wake-on-LAN, sent straight to the TV's address (no broadcast). Worked on a wired TV that was
    /// off: "standby" after 4 s, "on" after 10 s. Returns false if the address isn't known yet.
    @discardableResult
    func wakeOnLAN() -> Bool {
        guard !host.isEmpty, let mac = UserDefaults.standard.string(forKey: macKey).flatMap(Self.macBytes),
              let port = NWEndpoint.Port(rawValue: 9) else { return false }
        let packet = Data([UInt8](repeating: 0xFF, count: 6) + Array([[UInt8]](repeating: mac, count: 16).joined()))
        let conn = NWConnection(host: NWEndpoint.Host(host), port: port, using: .udp)
        conn.start(queue: .main)
        for i in 0..<3 {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.3 * Double(i)) {
                conn.send(content: packet, completion: .contentProcessed { _ in })
            }
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 2) { conn.cancel() }
        log("Wake-on-LAN sent")
        return true
    }

    /// Whether the TV answers at all, even in standby (it does while waking up).
    @MainActor func answers() async -> Bool {
        guard let url = URL(string: "http://\(host):\(httpPort)/api/v2/") else { return false }
        return (try? await Self.probeSession.data(from: url)) != nil
    }

    @MainActor func quietCheck() async {
        guard canQuietCheck, let url = URL(string: "http://\(host):\(httpPort)/api/v2/"),
              let (data, _) = try? await Self.probeSession.data(from: url) else { return }
        // The TV answered. Skip it if it says it's in standby; not every model says.
        let info = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any]
        let power = (info?["device"] as? [String: Any])?["PowerState"] as? String
        guard power == nil || power?.lowercased() == "on", canQuietCheck, !Task.isCancelled else { return }
        log("quiet check: TV answered (power: \(power ?? "not reported")), connecting")
        startConnecting()
    }

    /// Only for a TV that already approved this phone, so it never pops up an Allow prompt.
    private var canQuietCheck: Bool {
        !host.isEmpty && !isConnected && socket == nil && attemptsLeft == 0 && Date() >= quietUntil
            && !needsApproval
            && UserDefaults.standard.string(forKey: tokenKey) != nil
    }

    private func tryConnect(attempts: Int, id: Int) {
        guard reconnectID == id else { return }
        guard !isConnected, attempts > 0 else {
            attemptsLeft = 0
            return
        }
        attemptsLeft = attempts - 1
        // Don't interrupt an attempt the TV already answered (Allow prompt showing).
        if !socketOpened { openSocket() }
        DispatchQueue.main.asyncAfter(deadline: .now() + Self.openTimeout + 1) { [weak self] in
            self?.tryConnect(attempts: attempts - 1, id: id)
        }
    }

    /// The TV accepted the connection, then dropped it without saying why. A TV that's starting
    /// may do that, so allow for it once, and throughout the wait after On.
    private func noteDrop() {
        unexplainedDrops += 1
        log("dropped without a reason after \(openedAt.map { String(format: "%.1f s", Date().timeIntervalSince($0)) } ?? "?") (\(unexplainedDrops))")
        let approvedBefore = UserDefaults.standard.string(forKey: tokenKey) != nil
        let mayBeStarting = approvedBefore && !waitedForAnswer && (attemptsLeft > 0 || unexplainedDrops < 2)
        if !mayBeStarting { askForApproval(Self.approvalMessage) }
    }

    /// Stops everything automatic, including retries after On.
    private func askForApproval(_ message: String) {
        log("needs approval: stopping automatic tries")
        needsApproval = true
        reconnectID += 1
        attemptsLeft = 0
        status = message
    }

    private func showUnavailable(_ message: String) {
        status = attemptsLeft > 0 ? "Waiting for the TV to start…" : message
    }

    /// Plain-language reason a connection failed.
    private func reason(_ error: Error, wasConnected: Bool) -> String {
        if wasConnected { return "The TV disconnected. It may be off" }
        switch (error as? URLError)?.code {
        case .cannotConnectToHost?:
            return "The TV isn't ready yet. Wait a few seconds, then tap Connect"
        case .notConnectedToInternet?:
            return "The iPhone can't reach the TV. Check Wi-Fi, and Local Network for TV Remote in iPhone Settings"
        default:
            return "Can't reach the TV. Tap Connect to retry (code \((error as NSError).code))"
        }
    }

    private func closeSocket() {
        socket?.cancel(with: .goingAway, reason: nil)
        socket = nil
        session?.invalidateAndCancel()
        session = nil
        isConnected = false
        imeActive = false
        socketOpened = false
        openedAt = nil
    }

    func sendKey(_ key: String) {
        send(["method": "ms.remote.control",
              "params": ["Cmd": "Click", "DataOfCmd": key, "Option": "false", "TypeOfRemote": "SendRemoteKey"]])
    }

    /// Types into the Samsung on-screen keyboard (only while `imeActive`).
    func sendText(_ text: String) {
        send(["method": "ms.remote.control",
              "params": ["Cmd": Data(text.utf8).base64EncodedString(), "DataOfCmd": "base64", "TypeOfRemote": "SendInputString"]])
        send(["method": "ms.remote.control",
              "params": ["TypeOfRemote": "SendInputEnd"]])
    }

    // MARK: - Private

    private func send(_ object: [String: Any]) {
        guard isConnected, let socket,
              let data = try? JSONSerialization.data(withJSONObject: object),
              let text = String(data: data, encoding: .utf8) else { return }
        socket.send(.string(text)) { _ in }
    }

    private func receive(on ws: URLSessionWebSocketTask) {
        ws.receive { [weak self] result in
            DispatchQueue.main.async {
                guard let self, ws === self.socket else { return }
                switch result {
                case .success(.string(let text)):
                    self.handle(text)
                    self.receive(on: ws)
                case .success:
                    self.receive(on: ws)
                case .failure(let error):
                    let wasConnected = self.isConnected
                    self.log("closed: \(logDescription(error)), was connected: \(wasConnected)")
                    if self.socketOpened, !wasConnected, !self.needsApproval { self.noteDrop() }
                    self.closeSocket()
                    if !self.needsApproval {
                        self.showUnavailable(self.reason(error, wasConnected: wasConnected))
                    }
                }
            }
        }
    }

    private func handle(_ text: String) {
        guard let object = try? JSONSerialization.jsonObject(with: Data(text.utf8)) as? [String: Any],
              let event = object["event"] as? String else { return }
        switch event {
        case "ms.channel.connect":
            let saved = UserDefaults.standard.string(forKey: tokenKey)
            if let data = object["data"] as? [String: Any], let token = data["token"] as? String {
                UserDefaults.standard.set(token, forKey: tokenKey)
                log("approved; approval \(saved == nil ? "new" : saved == token ? "same as saved" : "changed")")
            } else {
                log("approved; no approval sent (saved: \(saved == nil ? "none" : "kept"))")
            }
            isConnected = true
            needsApproval = false
            attemptsLeft = 0
            status = "Connected"
            if !canWake { Task { await saveMAC() } }
        case "ms.channel.unauthorized":
            log("event: unauthorized (TV said no)")
            askForApproval("TV said no. Allow \"iPhone Remote\" in the TV's Device Connection Manager")
        case "ms.channel.timeOut":
            log("event: approval request timed out")
            askForApproval(Self.approvalMessage)
        case "ms.remote.imeStart":
            imeActive = true
        case "ms.remote.imeEnd":
            imeActive = false
        default:
            break
        }
    }

    func urlSession(_ session: URLSession, webSocketTask: URLSessionWebSocketTask,
                    didOpenWithProtocol protocol: String?) {
        guard webSocketTask === socket, !isConnected else { return }
        socketOpened = true
        openedAt = Date()
        lastAnswered = Date()
        log("accepted the connection")
        status = "Connecting… (allow it on the TV if asked)"
    }

    // The TV uses a self-signed certificate.
    func urlSession(_ session: URLSession,
                    didReceive challenge: URLAuthenticationChallenge,
                    completionHandler: @escaping (URLSession.AuthChallengeDisposition, URLCredential?) -> Void) {
        if challenge.protectionSpace.authenticationMethod == NSURLAuthenticationMethodServerTrust,
           let trust = challenge.protectionSpace.serverTrust {
            completionHandler(.useCredential, URLCredential(trust: trust))
        } else {
            completionHandler(.performDefaultHandling, nil)
        }
    }
}
