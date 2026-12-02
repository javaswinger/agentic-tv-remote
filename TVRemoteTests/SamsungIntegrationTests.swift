import Testing
import Foundation
@testable import TVRemote

/// The app's Samsung connection against a stand-in TV.
@MainActor
@Suite(.serialized)
final class SamsungIntegrationTests {
    let mock: MockTV
    let tokenKey = "samsungToken.127.0.0.1"

    private static var earlier: [SamsungTV] = []
    private static var earlierMocks: [MockTV] = []

    init() async throws {
        Self.earlier.forEach { $0.disconnect() }
        Self.earlier.removeAll()
        Self.earlierMocks.forEach { $0.stop() }
        Self.earlierMocks.removeAll()
        UserDefaults.standard.removeObject(forKey: tokenKey)
        mock = try MockTV()
        try await mock.start()
        Self.earlierMocks.append(mock)
    }

    private func makeTV() -> SamsungTV {
        let tv = SamsungTV(host: "127.0.0.1", wsPort: Int(mock.port), httpPort: 9)
        Self.earlier.append(tv)
        return tv
    }

    @Test("Approval: connects and saves the TV's approval")
    func approves() async {
        mock.answers = [.approve(token: "abc")]
        let tv = makeTV()
        tv.connect()
        #expect(await eventually { tv.isConnected })
        #expect(UserDefaults.standard.string(forKey: tokenKey) == "abc")
        tv.sendKey("KEY_VOLUP")
        #expect(await eventually { self.mock.keys == ["KEY_VOLUP"] })
    }

    @Test("Allow prompt timed out: no automatic retries")
    func timeOutStopsRetries() async {
        mock.answers = [.timeOut]
        let tv = makeTV()
        tv.connect()
        #expect(await eventually { tv.status.hasPrefix("Tap Connect, then") })
        tv.disconnect()
        tv.connectIfNeeded()          // coming back to the app
        await wait(0.5)
        #expect(mock.connections == 1)
        #expect(tv.status.hasPrefix("Tap Connect, then"))
    }

    @Test("TV said no: no automatic retries")
    func refusedStopsRetries() async {
        mock.answers = [.refuse]
        let tv = makeTV()
        tv.connect()
        #expect(await eventually { tv.status.hasPrefix("TV said no") })
        tv.disconnect()
        tv.connectIfNeeded()
        await wait(0.5)
        #expect(mock.connections == 1)
    }

    @Test("Dropped twice without a reason: treated as needing approval")
    func unexplainedDrops() async {
        UserDefaults.standard.set("old", forKey: tokenKey)   // approved before
        mock.answers = [.drop(after: 0.2)]
        let tv = makeTV()
        tv.connect()
        #expect(await eventually { !tv.isConnected && self.mock.connections == 1 })
        await wait(0.5)
        tv.connectIfNeeded()          // one drop is allowed (a TV that's starting)
        #expect(await eventually { self.mock.connections == 2 })
        await wait(0.5)
        #expect(tv.status.hasPrefix("Tap Connect, then"))
        tv.connectIfNeeded()
        await wait(0.5)
        #expect(mock.connections == 2)
    }

    @Test("Tapping Connect asks again after approval was needed")
    func connectButtonAsksAgain() async {
        mock.answers = [.timeOut, .approve(token: "new")]
        let tv = makeTV()
        tv.connect()
        #expect(await eventually { tv.status.hasPrefix("Tap Connect, then") })
        tv.connect()
        #expect(await eventually { tv.isConnected })
        #expect(mock.connections == 2)
    }
}
