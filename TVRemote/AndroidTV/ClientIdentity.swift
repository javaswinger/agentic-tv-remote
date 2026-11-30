import Foundation
import Security

/// The app's client certificate (client.p12, generated locally by scripts/setup.sh and never
/// committed). The DirecTV box remembers it after pairing, so every phone with this build
/// shares one pairing. Its password comes from Config/Local.xcconfig via Info.plist.
enum ClientIdentity {
    private static let loaded: (identity: SecIdentity, certificate: SecCertificate) = {
        guard let url = Bundle.main.url(forResource: "client", withExtension: "p12"),
              let data = try? Data(contentsOf: url) else {
            fatalError("client.p12 is missing. Run scripts/setup.sh, then rebuild.")
        }
        let password = Bundle.main.object(forInfoDictionaryKey: "ClientCertPassword") as? String ?? ""
        var items: CFArray?
        let options = [kSecImportExportPassphrase as String: password] as CFDictionary
        let status = SecPKCS12Import(data as CFData, options, &items)
        guard status == errSecSuccess,
              let array = items as? [[String: Any]],
              let entry = array.first,
              let rawIdentity = entry[kSecImportItemIdentity as String] else {
            fatalError("Couldn't load client.p12 (status \(status))")
        }
        let identity = rawIdentity as! SecIdentity
        var certificate: SecCertificate?
        SecIdentityCopyCertificate(identity, &certificate)
        return (identity, certificate!)
    }()

    static var identity: SecIdentity { loaded.identity }
    static var certificate: SecCertificate { loaded.certificate }
}

/// RSA modulus and exponent of a certificate's public key (leading zero bytes removed).
struct RSAKeyParts {
    let modulus: [UInt8]
    let exponent: [UInt8]

    init?(certificate: SecCertificate) {
        guard let key = SecCertificateCopyKey(certificate),
              let external = SecKeyCopyExternalRepresentation(key, nil) as Data? else { return nil }
        // PKCS#1 RSAPublicKey ::= SEQUENCE { modulus INTEGER, publicExponent INTEGER }
        let der = [UInt8](external)
        var i = 0

        func readLength() -> Int? {
            guard i < der.count else { return nil }
            let first = Int(der[i]); i += 1
            if first < 0x80 { return first }
            var len = 0
            for _ in 0..<(first & 0x7F) {
                guard i < der.count else { return nil }
                len = (len << 8) | Int(der[i]); i += 1
            }
            return len
        }

        func readInteger() -> [UInt8]? {
            guard i < der.count, der[i] == 0x02 else { return nil }
            i += 1
            guard let len = readLength(), i + len <= der.count else { return nil }
            let value = Array(der[i..<(i + len)])
            i += len
            return Array(value.drop(while: { $0 == 0 }))
        }

        guard der.first == 0x30 else { return nil }
        i = 1
        guard readLength() != nil,
              let n = readInteger(),
              let e = readInteger() else { return nil }
        modulus = n
        exponent = e
    }
}

extension Array where Element == UInt8 {
    init?(hex: String) {
        let chars = [Character](hex)  // a bare `Array` here would mean Array<UInt8>
        guard chars.count % 2 == 0 else { return nil }
        var bytes: [UInt8] = []
        var i = 0
        while i < chars.count {
            guard let b = UInt8(String(chars[i...(i + 1)]), radix: 16) else { return nil }
            bytes.append(b)
            i += 2
        }
        self = bytes
    }
}
