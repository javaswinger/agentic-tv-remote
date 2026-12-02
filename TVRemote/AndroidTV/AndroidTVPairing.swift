import Foundation
import CryptoKit

/// One-time pairing with the DirecTV Gemini Air (Android TV "polo" protocol, port 6467).
final class AndroidTVPairing: ObservableObject {
    enum Phase { case idle, connecting, enterCode, verifying, paired }

    @Published var phase: Phase = .idle
    @Published var errorMessage: String?

    private var connection: FramedTLSConnection?

    func start(host: String) {
        connection?.close()
        errorMessage = nil
        guard !host.isEmpty else {
            errorMessage = "Add the DirecTV box's IP address in Settings first."
            return
        }
        phase = .connecting
        let conn = FramedTLSConnection(host: host, port: 6467, identity: ClientIdentity.identity)
        conn.onReady = { [weak self] in
            self?.send { w in
                w.message(10) { p in            // pairing_request
                    p.string(1, "atvremote")    // service_name
                    p.string(2, "iPhone TV Remote") // client_name (shown on the TV)
                }
            }
        }
        conn.onMessage = { [weak self] in self?.handle($0) }
        conn.onClosed = { [weak self] error in
            guard let self, self.phase != .paired else { return }
            self.phase = .idle
            if self.errorMessage == nil {
                self.errorMessage = error ?? "The DirecTV box closed the connection."
            }
        }
        connection = conn
        conn.start()
    }

    func cancel() {
        connection?.close()
        connection = nil
    }

    func submit(code raw: String) {
        errorMessage = nil
        let code = raw.trimmingCharacters(in: .whitespaces).uppercased()
        guard code.count == 6, let codeBytes = [UInt8](hex: code) else {
            errorMessage = "The code is 6 characters (0–9 and A–F)."
            return
        }
        guard let serverCert = connection?.serverCertificate,
              let server = RSAKeyParts(certificate: serverCert),
              let client = RSAKeyParts(certificate: ClientIdentity.certificate) else {
            errorMessage = "Couldn't read the certificates. Start again."
            return
        }
        var hasher = SHA256()
        hasher.update(data: client.modulus)
        hasher.update(data: client.exponent)
        hasher.update(data: server.modulus)
        hasher.update(data: server.exponent)
        hasher.update(data: Array(codeBytes[1...]))
        let secret = Array(hasher.finalize())

        // The first byte of the code is a checksum of the rest.
        guard secret[0] == codeBytes[0] else {
            errorMessage = "That code doesn't match. Check it and try again."
            return
        }
        phase = .verifying
        send { w in
            w.message(40) { s in s.raw(1, secret) } // secret
        }
    }

    // MARK: - Protocol

    private func send(_ build: (inout ProtoWriter) -> Void) {
        var w = ProtoWriter()
        w.int(1, 2)   // protocol_version
        w.int(2, 200) // status OK
        build(&w)
        connection?.send(w.out)
    }

    private func handle(_ m: ProtoMessage) {
        let status = m.int(2) ?? 200
        guard status == 200 else {
            errorMessage = status == 402 ? "Wrong code. Tap Start pairing to try again."
                                         : "The DirecTV box returned error \(status)."
            phase = .idle
            connection?.close()
            return
        }
        if m.has(11) {                       // pairing_request_ack -> options
            send { w in
                w.message(20) { o in
                    o.message(1) { e in e.int(1, 3); e.int(2, 6) } // hex, 6 symbols
                    o.int(3, 1)                                     // ROLE_TYPE_INPUT
                }
            }
        } else if m.has(20) {                // options -> configuration
            send { w in
                w.message(30) { c in
                    c.message(1) { e in e.int(1, 3); e.int(2, 6) }
                    c.int(2, 1)
                }
            }
        } else if m.has(31) {                // configuration_ack: code is on screen
            phase = .enterCode
        } else if m.has(41) {                // secret_ack
            phase = .paired
            connection?.close()
        }
    }
}
