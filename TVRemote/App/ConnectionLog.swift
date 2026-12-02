import Foundation

/// What happened with the TV and box connections, kept on the phone so an odd moment can be
/// looked at afterwards (Settings > Connection log). Never sent anywhere. No addresses or keys.
final class ConnectionLog: ObservableObject {
    static let shared = ConnectionLog()

    struct Entry: Identifiable {
        let id = UUID()
        let time: Date
        let text: String
    }

    @Published private(set) var entries: [Entry] = []

    private static let limit = 500
    private let file = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        .appendingPathComponent("connection-log.txt")
    private var saveScheduled = false
    private static let stamp: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "MMM d HH:mm:ss.SSS"
        return f
    }()

    private init() {
        guard let text = try? String(contentsOf: file, encoding: .utf8) else { return }
        entries = text.split(separator: "\n").compactMap { line in
            let parts = line.split(separator: "\t", maxSplits: 1)
            guard parts.count == 2, let seconds = Double(parts[0]) else { return nil }
            return Entry(time: Date(timeIntervalSince1970: seconds), text: String(parts[1]))
        }
    }

    /// Safe to call from any thread.
    static func add(_ text: String) {
        let time = Date()
        DispatchQueue.main.async { shared.append(Entry(time: time, text: text)) }
    }

    private func append(_ entry: Entry) {
        entries.append(entry)
        if entries.count > Self.limit { entries.removeFirst(entries.count - Self.limit) }
        scheduleSave()
    }

    func clear() {
        entries = []
        scheduleSave()
    }

    /// For sharing: one line per event, oldest first.
    var text: String {
        entries.map { "\(Self.stamp.string(from: $0.time))  \($0.text)" }.joined(separator: "\n")
    }

    static func format(_ time: Date) -> String { stamp.string(from: time) }

    private func scheduleSave() {
        guard !saveScheduled else { return }
        saveScheduled = true
        DispatchQueue.main.asyncAfter(deadline: .now() + 1) { [self] in
            saveScheduled = false
            let lines = entries.map { "\($0.time.timeIntervalSince1970)\t\($0.text.replacingOccurrences(of: "\n", with: " "))" }
            try? FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
            try? lines.joined(separator: "\n").write(to: file, atomically: true, encoding: .utf8)
        }
    }
}

/// Short label for an error, e.g. "URLError -1004 (cannotConnectToHost)".
func logDescription(_ error: Error?) -> String {
    guard let error else { return "no error" }
    let ns = error as NSError
    return "\(ns.domain.replacingOccurrences(of: "NSURLErrorDomain", with: "URLError")) \(ns.code)"
}
