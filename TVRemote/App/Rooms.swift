import Foundation

/// A room = one Samsung TV + the DirecTV box plugged into it.
struct Room: Codable, Hashable, Identifiable {
    var id = UUID()
    var name: String
    var samsungHost: String
    var directvHost: String
}

/// Shape of entries in the optional, git-ignored Config/Rooms.plist.
private struct RoomConfig: Decodable {
    var name: String
    var samsungHost: String?
    var directvHost: String?
}

final class RoomStore: ObservableObject {
    @Published var rooms: [Room] {
        didSet { save() }
    }

    private static let key = "rooms.v1"

    /// Rooms from the bundled Rooms.plist, if the build included one.
    static var configuredRooms: [Room]? {
        guard let url = Bundle.main.url(forResource: "Rooms", withExtension: "plist"),
              let data = try? Data(contentsOf: url),
              let configs = try? PropertyListDecoder().decode([RoomConfig].self, from: data),
              !configs.isEmpty else { return nil }
        return configs.map {
            Room(name: $0.name, samsungHost: $0.samsungHost ?? "", directvHost: $0.directvHost ?? "")
        }
    }

    /// Set by the screenshot UI test (`-screenshots`): demo rooms that can't reach anything,
    /// and the real rooms on that simulator are left alone.
    static let screenshotMode = ProcessInfo.processInfo.arguments.contains("-screenshots")

    init() {
        if Self.screenshotMode {
            // `.invalid` names never resolve (RFC 6761), so nothing on the network is touched.
            rooms = [
                Room(name: "Living Room", samsungHost: "living-room-tv.invalid", directvHost: "living-room-box.invalid"),
                Room(name: "Bedroom", samsungHost: "bedroom-tv.invalid", directvHost: "bedroom-box.invalid")
            ]
        } else if let data = UserDefaults.standard.data(forKey: Self.key),
           let saved = try? JSONDecoder().decode([Room].self, from: data) {
            rooms = saved
        } else if let configured = Self.configuredRooms {
            rooms = configured
        } else {
            rooms = [
                Room(name: "Living Room", samsungHost: "", directvHost: ""),
                Room(name: "Bedroom", samsungHost: "", directvHost: "")
            ]
        }
    }

    /// Replaces the rooms with the ones from Rooms.plist.
    func reloadFromConfig() {
        if let configured = Self.configuredRooms {
            rooms = configured
        }
    }

    private func save() {
        guard !Self.screenshotMode else { return }
        if let data = try? JSONEncoder().encode(rooms) {
            UserDefaults.standard.set(data, forKey: Self.key)
        }
    }
}

/// Keeps the same room selected when rooms are added or removed; otherwise picks the nearest one.
func roomSelection(_ selected: Int, from old: [Room], to new: [Room]) -> Int {
    if old.indices.contains(selected),
       let index = new.firstIndex(where: { $0.id == old[selected].id }) {
        return index
    }
    return max(0, min(selected, new.count - 1))
}
