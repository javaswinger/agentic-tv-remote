import Foundation

/// Samsung Tizen TV remote over the local WebSocket API (wss://TV:8002).
/// The first connection shows an "Allow?" prompt on the TV; the token it returns is saved.
final class SamsungTV: NSObject, ObservableObject, URLSessionWebSocketDelegate {
    @Published var status = "Not connected"
    @Published var isConnected = false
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
    private var tokenKey: String { "samsungToken.\(host)" }

    init(host: String) {
        self.host = host
        super.init()
    }

    func connect() {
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
        if socket == nil { connect() }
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
        c.port = 8002
        c.path = "/api/v2/channels/samsung.remote.control"
        var query = [URLQueryItem(name: "name", value: Data("iPhone Remote".utf8).base64EncodedString())]
        if let token = UserDefaults.standard.string(forKey: tokenKey) {
            query.append(URLQueryItem(name: "token", value: token))
        }
        c.queryItems = query
        guard let url = c.url else { return }

        let s = URLSession(configuration: .default, delegate: self, delegateQueue: .main)
        let ws = s.webSocketTask(with: url)
        session = s
        socket = ws
        status = attemptsLeft > 0 ? "Waiting for the TV to start…" : "Connecting…"
        ws.resume()
        receive(on: ws)

        DispatchQueue.main.asyncAfter(deadline: .now() + Self.openTimeout) { [weak self, weak ws] in
            guard let self, let ws, ws === self.socket, !self.socketOpened else { return }
            self.closeSocket()
            self.showUnavailable("TV is off or not on the network. Tap On, or Connect to retry")
        }
    }

    func disconnect() {
        reconnectID += 1
        attemptsLeft = 0
        closeSocket()
        status = "Not connected"
    }

    /// Turns the TV off. Its network goes down too, so drop the connection afterwards.
    func powerOff() {
        reconnectID += 1
        attemptsLeft = 0
        guard isConnected else { return }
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
        quietUntil = .distantPast
        reconnectID += 1
        tryConnect(attempts: attempts, id: reconnectID)
    }

    /// Connects if the TV has come on by itself. Leaves the status alone until the TV answers.
    @MainActor func quietCheck() async {
        guard canQuietCheck, let url = URL(string: "http://\(host):8001/api/v2/"),
              let (data, _) = try? await Self.probeSession.data(from: url) else { return }
        // The TV answered. Skip it if it says it's in standby; not every model says.
        let info = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any]
        let power = (info?["device"] as? [String: Any])?["PowerState"] as? String
        guard power == nil || power?.lowercased() == "on", canQuietCheck, !Task.isCancelled else { return }
        connect()
    }

    /// Only for a TV that already approved this phone, so it never pops up an Allow prompt.
    private var canQuietCheck: Bool {
        !host.isEmpty && !isConnected && socket == nil && attemptsLeft == 0 && Date() >= quietUntil
            && !status.hasPrefix("TV said no") && !status.hasPrefix("Tap Connect, then")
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
                    self.closeSocket()
                    if !self.status.hasPrefix("TV said no"), !self.status.hasPrefix("Tap Connect, then") {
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
            if let data = object["data"] as? [String: Any], let token = data["token"] as? String {
                UserDefaults.standard.set(token, forKey: tokenKey)
            }
            isConnected = true
            attemptsLeft = 0
            status = "Connected"
        case "ms.channel.unauthorized":
            status = "TV said no. Allow \"iPhone Remote\" in the TV's Device Connection Manager"
        case "ms.channel.timeOut":
            status = "Tap Connect, then choose Allow on the TV"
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
