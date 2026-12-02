import Foundation
import Network
@testable import TVRemote

/// A stand-in DirecTV box on the Simulator's own network: the Android TV remote protocol over TLS,
/// with the behaviors seen on the real box (from the connection log).
final class MockBox {
    private(set) var port: UInt16 = 0
    private let listener: NWListener
    private var connections: [NWConnection] = []

    /// Every key and link the app sent, in order: "key 26", "link https://…".
    private(set) var received: [String] = []
    private(set) var connectCount = 0

    var isOn = true
    var front = "com.att.tv.openvideo"
    /// Ping every `pingInterval` seconds (the real box: 5). nil = never (a silently dead box).
    var pingInterval: TimeInterval? = 0.5
    /// Package to report for a link, or nil to reject it (the box drops the connection).
    var appForLink: (String) -> String? = { link in
        BoxApp.all.first { link.hasPrefix($0.link) || link.contains($0.package) }?.package
            ?? (link.contains("youtube") ? "com.google.android.youtube.tv" : link.contains("primevideo") ? "com.amazon.amazonvideo.livingroom" : nil)
    }
    /// Run after an app link opens an app (for example, DIRECTV taking over).
    var afterOpen: ((MockBox, String) -> Void)?
    /// The screensaver ignores links until the box gets Home.
    var ignoresLinksOnScreensaver = true

    init() throws {
        let tls = NWProtocolTLS.Options()
        sec_protocol_options_set_local_identity(tls.securityProtocolOptions, sec_identity_create(ClientIdentity.identity)!)
        listener = try NWListener(using: NWParameters(tls: tls), on: .any)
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
        connections.forEach { $0.cancel() }
        listener.cancel()
    }

    // MARK: - Sending

    private func frame(_ body: [UInt8]) -> Data {
        var w = ProtoWriter()
        w.varint(UInt64(body.count))
        return Data(w.out + body)
    }

    private func sendAll(_ body: [UInt8]) {
        for c in connections { c.send(content: frame(body), completion: .contentProcessed { _ in }) }
    }

    func report(app package: String) {
        front = package
        var w = ProtoWriter()
        w.message(20) { i in i.message(1) { a in a.string(12, package) } }
        sendAll(w.out)
    }

    func reportPower() {
        var w = ProtoWriter()
        w.message(40) { s in s.int(1, isOn ? 1 : 0) }
        sendAll(w.out)
    }

    /// Drops every connection, as the box does after rejecting a link.
    func dropConnections() {
        connections.forEach { $0.cancel() }
        connections.removeAll()
    }

    // MARK: - Receiving

    private func accept(_ conn: NWConnection) {
        connectCount += 1
        connections.append(conn)
        conn.start(queue: .main)
        var buffer: [UInt8] = []
        func receive() {
            conn.receive(minimumIncompleteLength: 1, maximumLength: 65536) { [weak self] data, _, done, error in
                guard let self else { return }
                if let data { buffer += data; self.drain(&buffer, conn) }
                if done || error != nil { self.connections.removeAll { $0 === conn }; return }
                receive()
            }
        }
        receive()
        // remote_configure, remote_set_active, power, app in front
        conn.send(content: frame([0x0A, 0x00]) + frame([0x12, 0x00]), completion: .contentProcessed { _ in })
        var power = ProtoWriter(); power.message(40) { s in s.int(1, isOn ? 1 : 0) }
        var front = ProtoWriter(); front.message(20) { i in i.message(1) { a in a.string(12, self.front) } }
        conn.send(content: frame(power.out) + frame(front.out), completion: .contentProcessed { _ in })
        schedulePing(conn)
    }

    private func schedulePing(_ conn: NWConnection) {
        guard let interval = pingInterval else { return }
        DispatchQueue.main.asyncAfter(deadline: .now() + interval) { [weak self, weak conn] in
            guard let self, let conn, self.connections.contains(where: { $0 === conn }) else { return }
            conn.send(content: self.frame([0x42, 0x02, 0x08, 0x01]), completion: .contentProcessed { _ in })
            self.schedulePing(conn)
        }
    }

    private func drain(_ buffer: inout [UInt8], _ conn: NWConnection) {
        while true {
            var i = 0, length: UInt64 = 0, shift: UInt64 = 0, complete = false
            while i < buffer.count {
                let b = buffer[i]; i += 1
                length |= UInt64(b & 0x7F) << shift
                if b & 0x80 == 0 { complete = true; break }
                shift += 7
            }
            guard complete, buffer.count - i >= Int(length) else { return }
            let body = Array(buffer[i..<(i + Int(length))])
            buffer.removeFirst(i + Int(length))
            handle(ProtoMessage(body))
        }
    }

    private func handle(_ m: ProtoMessage) {
        if let key = m.message(10)?.int(1) {
            received.append("key \(key)")
            switch key {
            case KeyCode.sleep: isOn = false; reportPower()
            case KeyCode.wakeUp: if !isOn { isOn = true; reportPower() }
            case KeyCode.home: if isOn { report(app: "com.att.tv.openvideo") }
            default: break
            }
        } else if let link = m.message(90)?.string(1) {
            received.append("link \(link)")
            if !isOn || (ignoresLinksOnScreensaver && front == "com.glance.tv.directv") { return }   // ignored
            guard let package = appForLink(link) else {
                var e = ProtoWriter(); e.message(3) { $0.int(1, 7) }
                sendAll(e.out)
                dropConnections()
                return
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) { [weak self] in
                guard let self else { return }
                self.report(app: package)
                self.afterOpen?(self, package)
            }
        }
    }

    var keys: [Int] { received.compactMap { $0.hasPrefix("key ") ? Int($0.dropFirst(4)) : nil } }
    var links: [String] { received.filter { $0.hasPrefix("link ") }.map { String($0.dropFirst(5)) } }
}

/// Waits until `condition` is true (checked on the main thread), up to `timeout` seconds.
@MainActor
func eventually(_ timeout: TimeInterval = 5, _ condition: () -> Bool) async -> Bool {
    let end = Date().addingTimeInterval(timeout)
    while Date() < end {
        if condition() { return true }
        try? await Task.sleep(for: .milliseconds(50))
    }
    return condition()
}

@MainActor
func wait(_ seconds: TimeInterval) async {
    try? await Task.sleep(for: .milliseconds(Int(seconds * 1000)))
}
