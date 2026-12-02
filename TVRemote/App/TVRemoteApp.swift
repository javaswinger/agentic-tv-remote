import SwiftUI

@main
struct TVRemoteApp: App {
    var body: some Scene {
        WindowGroup {
            if ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] != nil {
                // Unit and integration tests run inside the app: never reach the real TVs and boxes.
                Text("Running tests")
            } else {
                ContentView()
            }
        }
    }
}
