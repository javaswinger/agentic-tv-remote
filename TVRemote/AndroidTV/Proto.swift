import Foundation

/// Minimal protobuf encoder — just enough for the Android TV remote protocol.
struct ProtoWriter {
    private(set) var out: [UInt8] = []

    mutating func varint(_ value: UInt64) {
        var v = value
        while v >= 0x80 {
            out.append(UInt8(v & 0x7F) | 0x80)
            v >>= 7
        }
        out.append(UInt8(v))
    }

    /// Varint field (int32 / enum / bool).
    mutating func int(_ field: Int, _ value: Int) {
        varint(UInt64(field << 3))
        varint(UInt64(bitPattern: Int64(value)))
    }

    /// Length-delimited field (bytes / sub-message).
    mutating func raw(_ field: Int, _ data: [UInt8]) {
        varint(UInt64(field << 3 | 2))
        varint(UInt64(data.count))
        out.append(contentsOf: data)
    }

    mutating func string(_ field: Int, _ value: String) {
        raw(field, Array(value.utf8))
    }

    mutating func message(_ field: Int, _ build: (inout ProtoWriter) -> Void) {
        var sub = ProtoWriter()
        build(&sub)
        raw(field, sub.out)
    }
}

/// Minimal protobuf decoder: field number -> values.
struct ProtoMessage {
    enum Value {
        case varint(UInt64)
        case bytes([UInt8])
    }

    let fields: [Int: [Value]]

    init(_ bytes: [UInt8]) {
        fields = ProtoMessage.parse(bytes)
    }

    private static func parse(_ b: [UInt8]) -> [Int: [Value]] {
        var result: [Int: [Value]] = [:]
        var i = 0

        func readVarint() -> UInt64? {
            var value: UInt64 = 0
            var shift: UInt64 = 0
            while i < b.count {
                let byte = b[i]
                i += 1
                value |= UInt64(byte & 0x7F) << shift
                if byte & 0x80 == 0 { return value }
                shift += 7
                if shift > 63 { return nil }
            }
            return nil
        }

        while i < b.count {
            guard let key = readVarint() else { break }
            let field = Int(key >> 3)
            switch key & 7 {
            case 0:
                guard let v = readVarint() else { return result }
                result[field, default: []].append(.varint(v))
            case 1:
                i += 8
            case 2:
                guard let len = readVarint(), i + Int(len) <= b.count else { return result }
                result[field, default: []].append(.bytes(Array(b[i..<(i + Int(len))])))
                i += Int(len)
            case 5:
                i += 4
            default:
                return result
            }
        }
        return result
    }

    func has(_ field: Int) -> Bool { fields[field] != nil }

    func int(_ field: Int) -> Int? {
        if case .varint(let v)? = fields[field]?.last { return Int(truncatingIfNeeded: v) }
        return nil
    }

    func bytes(_ field: Int) -> [UInt8]? {
        if case .bytes(let d)? = fields[field]?.last { return d }
        return nil
    }

    func message(_ field: Int) -> ProtoMessage? {
        bytes(field).map { ProtoMessage($0) }
    }

    func string(_ field: Int) -> String? {
        bytes(field).map { String(decoding: $0, as: UTF8.self) }
    }
}
