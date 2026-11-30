import Foundation
import Network
import Security

private final class PeerCertificateBox {
    var certificate: SecCertificate?
}

/// TLS connection with a client certificate, carrying varint-length-prefixed protobuf messages.
/// All callbacks run on the main queue.
final class FramedTLSConnection {
    var onReady: (() -> Void)?
    var onMessage: ((ProtoMessage) -> Void)?
    var onClosed: ((String?) -> Void)?

    private let connection: NWConnection
    private let peer: PeerCertificateBox
    private var buffer: [UInt8] = []
    private var finished = false

    /// True once the TCP/TLS handshake completed.
    private(set) var becameReady = false
    /// True if the failure was in TLS (an unpaired box rejects our certificate).
    private(set) var tlsFailed = false

    /// The device's certificate (needed to compute the pairing secret).
    var serverCertificate: SecCertificate? { peer.certificate }

    init(host: String, port: UInt16, identity: SecIdentity) {
        let box = PeerCertificateBox()
        let tls = NWProtocolTLS.Options()
        let sec = tls.securityProtocolOptions
        if let id = sec_identity_create(identity) {
            sec_protocol_options_set_local_identity(sec, id)
        }
        // Android TV uses a self-signed certificate: accept it, but remember it.
        sec_protocol_options_set_verify_block(sec, { _, trust, complete in
            let secTrust = sec_trust_copy_ref(trust).takeRetainedValue()
            if let chain = SecTrustCopyCertificateChain(secTrust) as? [SecCertificate] {
                box.certificate = chain.first
            }
            complete(true)
        }, DispatchQueue.main)

        let params = NWParameters(tls: tls)
        connection = NWConnection(host: NWEndpoint.Host(host),
                                  port: NWEndpoint.Port(rawValue: port)!,
                                  using: params)
        peer = box
    }

    func start() {
        connection.stateUpdateHandler = { [weak self] state in
            guard let self else { return }
            switch state {
            case .ready:
                self.becameReady = true
                self.onReady?()
            case .waiting(let error), .failed(let error):
                self.finish(error)
            case .cancelled:
                self.finish(nil)
            default:
                break
            }
        }
        connection.start(queue: .main)
        receive()
    }

    func send(_ message: [UInt8]) {
        var w = ProtoWriter()
        w.varint(UInt64(message.count))
        connection.send(content: Data(w.out + message), completion: .contentProcessed { _ in })
    }

    /// Close without firing onClosed.
    func close() {
        onClosed = nil
        onMessage = nil
        onReady = nil
        connection.cancel()
    }

    private func finish(_ error: NWError?) {
        guard !finished else { return }
        finished = true
        if case .tls? = error { tlsFailed = true }
        connection.cancel()
        onClosed?(error?.localizedDescription)
    }

    private func receive() {
        connection.receive(minimumIncompleteLength: 1, maximumLength: 65536) { [weak self] data, _, isComplete, error in
            guard let self else { return }
            if let data, !data.isEmpty {
                self.buffer.append(contentsOf: data)
                self.drain()
            }
            if isComplete || error != nil {
                self.finish(error)
                return
            }
            self.receive()
        }
    }

    private func drain() {
        while true {
            var idx = 0
            var length: UInt64 = 0
            var shift: UInt64 = 0
            var complete = false
            while idx < buffer.count {
                let b = buffer[idx]
                idx += 1
                length |= UInt64(b & 0x7F) << shift
                if b & 0x80 == 0 { complete = true; break }
                shift += 7
            }
            guard complete, buffer.count - idx >= Int(length) else { return }
            let body = Array(buffer[idx..<(idx + Int(length))])
            buffer.removeFirst(idx + Int(length))
            onMessage?(ProtoMessage(body))
        }
    }
}
