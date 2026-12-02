import Testing
import Foundation
@testable import TVRemote

/// The app's box connection against a stand-in box. Waits run 4× faster than in the app.
@MainActor
@Suite(.serialized)
final class BoxIntegrationTests {
    let box: MockBox
    var remote: AndroidTVRemote!

    /// Remotes from earlier tests: stopped first, or their reconnects could reach this test's box.
    private static var earlier: [AndroidTVRemote] = []
    private static var earlierBoxes: [MockBox] = []

    init() async throws {
        AndroidTVRemote.timeScale = 0.25   // left as is: no other test uses the box connection
        Self.earlier.forEach { $0.disconnect() }
        Self.earlier.removeAll()
        Self.earlierBoxes.forEach { $0.stop() }
        Self.earlierBoxes.removeAll()
        box = try MockBox()
        try await box.start()
        Self.earlierBoxes.append(box)
    }

    private func connected() async -> AndroidTVRemote {
        let r = AndroidTVRemote(host: "127.0.0.1", port: box.port)
        Self.earlier.append(r)
        r.connect()
        _ = await eventually { r.isConnected }
        await wait(0.3)
        remote = r
        return r
    }

    private let hulu = BoxApp.all.first { $0.name == "Hulu" }!
    private let netflix = BoxApp.all.first { $0.name == "Netflix" }!
    private let prime = BoxApp.prime

    @Test func connects() async {
        let r = await connected()
        #expect(r.isConnected)
        #expect(r.status == "Connected")
    }

    @Test("Reconnects when the box goes silent (15 s in the app)")
    func reconnectsAfterSilence() async {
        box.pingInterval = nil
        _ = await connected()
        #expect(await eventually(8) { self.box.connectCount >= 2 })
    }

    @Test func opensAnApp() async {
        let r = await connected()
        r.open(netflix)
        #expect(await eventually { r.openingApp == nil && self.box.front == "com.netflix.ninja" })
        #expect(box.links == ["https://www.netflix.com/title"])
        #expect(r.openFailed == nil)
    }

    @Test("An app that's already open isn't opened again")
    func alreadyOpen() async {
        box.front = "com.netflix.ninja"
        let r = await connected()
        r.open(netflix)
        await wait(0.5)
        #expect(box.links.isEmpty)
    }

    @Test("Hulu gets exactly one OK after it appears")
    func huluOneOK() async {
        let r = await connected()
        r.open(hulu)
        await wait(3)
        #expect(box.keys.filter { $0 == KeyCode.center }.count == 1)
    }

    @Test("A new tap cancels Hulu's pending OK")
    func huluOKCancelled() async {
        let r = await connected()
        r.open(hulu)
        await wait(0.2)
        r.open(prime)
        await wait(3)
        #expect(!box.keys.contains(KeyCode.center))
    }

    @Test("Reopens the app when DIRECTV takes over")
    func reopensAfterTakeover() async {
        var took = false
        box.afterOpen = { box, _ in
            guard !took else { return }
            took = true
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) { box.report(app: "com.att.tv.openvideo") }
        }
        let r = await connected()
        r.open(netflix)
        #expect(await eventually(6) { self.box.links.count == 2 })
        #expect(await eventually { self.box.front == "com.netflix.ninja" })
    }

    @Test("Also reopens when the takeover shows only the box's pop-up")
    func reopensAfterPopUp() async {
        var took = false
        box.afterOpen = { box, _ in
            guard !took else { return }
            took = true
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) { box.report(app: "com.android.systemui") }
        }
        let r = await connected()
        r.open(netflix)
        #expect(await eventually(6) { self.box.links.count == 2 })
    }

    @Test("Pressing a button stops the reopen watch")
    func buttonStopsReopen() async {
        let r = await connected()
        r.open(netflix)
        _ = await eventually { self.box.front == "com.netflix.ninja" }
        r.sendKey(KeyCode.back)
        box.report(app: "com.att.tv.openvideo")
        await wait(1.5)
        #expect(box.links.count == 1)
    }

    @Test("A rejected link reconnects and says the app didn't open")
    func rejectedLink() async {
        box.appForLink = { _ in nil }
        let r = await connected()
        r.open(netflix)
        #expect(await eventually { r.openFailed == "Netflix" })
        #expect(await eventually { self.box.connectCount >= 2 && r.isConnected })
    }

    @Test("From the screensaver: Wake, then Home, then the link")
    func screensaver() async {
        box.front = "com.glance.tv.directv"
        let r = await connected()
        r.open(prime)
        #expect(await eventually(6) { self.box.front == "com.amazon.amazonvideo.livingroom" })
        #expect(box.received.prefix(3).map { $0.components(separatedBy: " ")[0] } == ["key", "key", "link"])
        #expect(Array(box.keys.prefix(2)) == [KeyCode.wakeUp, KeyCode.home])
    }

    @Test("On with the TV off: sleep, wake, Home")
    func powerOnCycle() async {
        let r = await connected()
        r.powerOn(tvIsOff: true)
        #expect(await eventually(6) { self.box.keys.contains(KeyCode.home) })
        #expect(box.keys == [KeyCode.sleep, KeyCode.wakeUp, KeyCode.home])
    }

    @Test("Several taps while turning on: one power-on, and the last app opens")
    func lastTapWins() async {
        box.isOn = false
        let r = await connected()
        r.powerOn(tvIsOff: true)
        r.openWhenReady(netflix)
        r.openWhenReady(hulu)
        r.openWhenReady(prime)
        #expect(await eventually(10) { !self.box.links.isEmpty })
        await wait(0.5)
        #expect(box.links == [BoxApp.prime.link])
        #expect(box.keys.filter { $0 == KeyCode.sleep }.count == 1)
    }
}
