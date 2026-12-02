import Foundation
import Network
@testable import TVRemote

/// A stand-in Samsung TV: the remote-control WebSocket over TLS, answering each connection the
/// way the real TV did in one of its moods.
final class MockTV {
    enum Answer {
        case approve(token: String)           // ms.channel.connect
        case timeOut                          // the Allow prompt went unanswered
        case refuse                           // ms.channel.unauthorized
        case drop(after: TimeInterval)        // accepts, then closes without saying why
        case wait                             // accepts and says nothing (Allow prompt showing)
    }

    private(set) var port: UInt16 = 0
    private(set) var connections = 0
    private(set) var keys: [String] = []
    /// How to answer each connection in turn; the last one repeats.
    var answers: [Answer] = [.approve(token: "1")]

    private let listener: NWListener
    private var open: [NWConnection] = []

    init() throws {
        let tls = NWProtocolTLS.Options()
        sec_protocol_options_set_local_identity(tls.securityProtocolOptions, sec_identity_create(ClientIdentity.identity)!)
        let params = NWParameters(tls: tls)
        params.defaultProtocolStack.applicationProtocols.insert(NWProtocolWebSocket.Options(), at: 0)
        listener = try NWListener(using: params, on: .any)
    }

    func start() async throws {
        listener.newConnectionHandler = { [weak self] conn in self?.accept(conn) }
        await withCheckedContinuation { (done: CheckedContinuation<Void, Never>) in
            var resumed = false
            listener.stateUpdateHandler = { [weak self] state in
                if case .ready = state, !resumed {
                    resumed = true
                    self?.port = self?.listener.port?.rawValue ?? 0
                    done.resume()
                }
            }
            listener.start(queue: .main)
        }
    }

    func stop() {
        open.forEach { $0.cancel() }
        listener.cancel()
    }

    private func send(_ object: [String: Any], on conn: NWConnection) {
        let data = try! JSONSerialization.data(withJSONObject: object)
        let meta = NWProtocolWebSocket.Metadata(opcode: .text)
        conn.send(content: data, contentContext: NWConnection.ContentContext(identifier: "t", metadata: [meta]),
                  isComplete: true, completion: .contentProcessed { _ in })
    }

    private func accept(_ conn: NWConnection) {
        let answer = answers[min(connections, answers.count - 1)]
        connections += 1
        open.append(conn)
        conn.stateUpdateHandler = { [weak self, weak conn] state in
            guard let self, let conn, case .ready = state else { return }
            switch answer {
            case .approve(let token):
                self.send(["event": "ms.channel.connect", "data": ["token": token]], on: conn)
            case .timeOut:
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) { self.send(["event": "ms.channel.timeOut"], on: conn) }
            case .refuse:
                self.send(["event": "ms.channel.unauthorized"], on: conn)
            case .drop(let after):
                DispatchQueue.main.asyncAfter(deadline: .now() + after) { conn.cancel() }
            case .wait:
                break
            }
            self.receive(conn)
        }
        conn.start(queue: .main)
    }

    private func receive(_ conn: NWConnection) {
        conn.receiveMessage { [weak self] data, _, _, error in
            guard let self, error == nil else { return }
            if let data, let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
               let params = object["params"] as? [String: Any], let key = params["DataOfCmd"] as? String {
                self.keys.append(key)
            }
            self.receive(conn)
        }
    }
}
