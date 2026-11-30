import Foundation

/// Samsung Tizen TV remote over the local WebSocket API (wss://TV:8002).
/// The first connection shows an "Allow?" prompt on the TV; the token it returns is saved.
final class SamsungTV: NSObject, ObservableObject, URLSessionDelegate {
    @Published var status = "Not connected"
    @Published var isConnected = false
    /// True while a Samsung app has its on-screen keyboard open.
    @Published var imeActive = false

    let host: String

    private var session: URLSession?
    private var socket: URLSessionWebSocketTask?
    private var reconnectID = 0
    private var tokenKey: String { "samsungToken.\(host)" }

    init(host: String) {
        self.host = host
        super.init()
    }

    func connect() {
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
        status = "Connecting… (allow it on the TV if asked)"
        ws.resume()
        receive(on: ws)
    }

    func disconnect() {
        reconnectID += 1
        closeSocket()
    }

    /// Turns the TV off. Its network goes down too, so drop the connection afterwards.
    func powerOff() {
        reconnectID += 1
        guard isConnected else { return }
        sendKey("KEY_POWER")
        let id = reconnectID
        DispatchQueue.main.asyncAfter(deadline: .now() + 1) { [weak self] in
            guard let self, self.reconnectID == id else { return }
            self.closeSocket()
            self.status = "Off"
        }
    }

    /// Keeps trying to connect while the TV starts up.
    func connectWhenOn(attempts: Int = 8) {
        reconnectID += 1
        tryConnect(attempts: attempts, id: reconnectID)
    }

    private func tryConnect(attempts: Int, id: Int) {
        guard reconnectID == id, !isConnected, attempts > 0 else { return }
        connect()
        DispatchQueue.main.asyncAfter(deadline: .now() + 5) { [weak self] in
            self?.tryConnect(attempts: attempts - 1, id: id)
        }
    }

    private func closeSocket() {
        socket?.cancel(with: .goingAway, reason: nil)
        socket = nil
        session?.invalidateAndCancel()
        session = nil
        isConnected = false
        imeActive = false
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
                    self.isConnected = false
                    self.imeActive = false
                    if !self.status.hasPrefix("TV said no"), !self.status.hasPrefix("Allow it") {
                        self.status = "Can't reach \(self.host): \(error.localizedDescription)"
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
            status = "Connected"
        case "ms.channel.unauthorized":
            status = "TV said no. Allow \"iPhone Remote\" in the TV's Device Connection Manager"
        case "ms.channel.timeOut":
            status = "Allow it on the TV, then tap Connect"
        case "ms.remote.imeStart":
            imeActive = true
        case "ms.remote.imeEnd":
            imeActive = false
        default:
            break
        }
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
