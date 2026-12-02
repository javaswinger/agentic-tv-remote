import Testing
@testable import TVRemote

struct ProtoTests {
    private func hex(_ s: String) -> [UInt8] { [UInt8](hex: s)! }

    @Test func varint() {
        var w = ProtoWriter()
        w.varint(615)
        #expect(w.out == [0xE7, 0x04])
    }

    @Test("A key press is 6 bytes: Volume Up, short press")
    func keyPress() {
        var w = ProtoWriter()
        w.message(10) { k in k.int(1, KeyCode.volumeUp); k.int(2, 3) }
        #expect(w.out == hex("520408181003"))
    }

    @Test("An app link is field 90 with the link as field 1")
    func appLink() {
        var w = ProtoWriter()
        w.message(90) { l in l.string(1, "https://tv.apple.com") }
        #expect(w.out == hex("d205160a1468747470733a2f2f74762e6170706c652e636f6d"))
    }

    @Test("The box's 'app in front' message gives the package name")
    func appInFront() {
        let m = ProtoMessage(hex("a2011b0a196217636f6d2e68756c752e6c6976696e67726f6f6d706c7573"))
        #expect(m.message(20)?.message(1)?.string(12) == "com.hulu.livingroomplus")
    }

    @Test("The box's power report: 1 = on, 0 = asleep")
    func power() {
        #expect(ProtoMessage(hex("c202020801")).message(40)?.int(1) == 1)
        #expect(ProtoMessage(hex("c202020800")).message(40)?.int(1) == 0)
    }

    @Test func truncatedMessageDoesNotCrash() {
        let m = ProtoMessage(hex("a2011b0a19"))
        #expect(m.message(20) == nil)
    }

    @Test func hexParsing() {
        #expect([UInt8](hex: "0aFf") == [0x0A, 0xFF])
        #expect([UInt8](hex: "abc") == nil)
        #expect([UInt8](hex: "zz") == nil)
    }
}
