import Testing
@testable import TVRemote

/// A model of DIRECTV's search keyboard, built from the user's notes and photo:
/// letters a–m / n–z with [123] left of the top row; numbers 1–5 / 6–0 with [abc];
/// delete right of the top row, space right of the bottom row. RIGHT stops at the end,
/// LEFT from the bottom row's first key opens the side menu (an error here).
struct KeyboardModel {
    private let pages = [[Array("abcdefghijklm"), Array("nopqrstuvwxyz")], [Array("12345"), Array("67890")]]
    var page = 0
    var row = -1          // -1 = microphone
    var col = 0
    var text = ""
    var error: String?

    mutating func press(_ key: Int) {
        guard error == nil else { return }
        let width = pages[page][0].count
        switch key {
        case KeyCode.down:
            if row == -1 { row = 0; col = 0 } else if row == 0, col >= 0 { row = 1 } else { error = "down from \(row),\(col)" }
        case KeyCode.up:
            if row == 1 { row = 0 } else if row == 0 { row = -1 }
        case KeyCode.left:
            if row == 0, col >= 0 { col -= 1 } else if row == 1, col > 0 { col -= 1 } else { error = "left into the side menu" }
        case KeyCode.right:
            if row >= 0, col < width { col += 1 }
        case KeyCode.center:
            if row < 0 { error = "OK on the microphone" }
            else if col == -1 { page = 1 - page }
            else if col == width { if row == 0 { if !text.isEmpty { text.removeLast() } } else { text += " " } }
            else { text.append(pages[page][row][col]) }
        default:
            error = "unexpected key \(key)"
        }
    }
}

struct DirecTVKeyboardTests {
    private func type(_ text: String) -> KeyboardModel {
        var keyboard = DirecTVKeyboard()
        var model = KeyboardModel()
        for key in keyboard.plan(text).keys { model.press(key) }
        return model
    }

    @Test("Every 2-character combination types correctly and ends on letters")
    func allPairs() {
        let chars = Array("abcdefghijklmnopqrstuvwxyz0123456789 ")
        for a in chars {
            for b in chars {
                let text = String([a, b])
                let model = type(text)
                #expect(model.error == nil, "\(text): \(model.error ?? "")")
                #expect(model.text == text)
                #expect(model.page == 0, "\(text) left the numbers page showing")
            }
        }
    }

    @Test(arguments: ["apollo 13 movie", "60 minutes", "24", "yellowstone", "49ers", "the bear"])
    func titles(_ title: String) {
        let model = type(title)
        #expect(model.error == nil)
        #expect(model.text == title)
    }

    @Test func skipsSymbols() {
        var keyboard = DirecTVKeyboard()
        let plan = keyboard.plan("9-1-1!")
        #expect(plan.skipped == ["-", "-", "!"])
    }

    @Test func firstPressLeavesTheMicrophone() {
        var keyboard = DirecTVKeyboard()
        #expect(keyboard.plan("a").keys == [KeyCode.down, KeyCode.center])
    }
}
