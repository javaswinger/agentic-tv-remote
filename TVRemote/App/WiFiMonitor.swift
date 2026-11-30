import Foundation
import Network

/// Whether the phone is on Wi-Fi. The TVs and boxes can't be reached over cellular.
final class WiFiMonitor: ObservableObject {
    @Published private(set) var isOnWiFi = true

    private let monitor = NWPathMonitor(requiredInterfaceType: .wifi)

    init() {
        monitor.pathUpdateHandler = { [weak self] path in
            let on = path.status == .satisfied
            if self?.isOnWiFi != on { self?.isOnWiFi = on }
        }
        monitor.start(queue: .main)
    }

    deinit { monitor.cancel() }
}
