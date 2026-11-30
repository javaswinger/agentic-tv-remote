import Foundation

/// Plans remote presses to "type" on DirecTV's on-screen search keyboard:
///
///   [123] a b c d e f g h i j k l m [⌫ = rewind]
///         n o p q r s t u v w x y z [␣ = fast-forward]
///
///   [abc] 1 2 3 4 5 [⌫ = rewind]
///         6 7 8 9 0 [␣ = fast-forward]
///
/// When the search screen opens, the highlight is on the microphone; one DOWN lands on "a".
/// LEFT from "n" or "6" leaves the keyboard for DirecTV's side menu, so `[123]` and `[abc]`
/// are only ever reached along the top row.
struct DirecTVKeyboard {
    private enum Page {
        case letters, numbers

        var rows: [[Character]] {
            switch self {
            case .letters: return [Array("abcdefghijklm"), Array("nopqrstuvwxyz")]
            case .numbers: return [Array("12345"), Array("67890")]
            }
        }

        /// Column of delete (top) and space (bottom), right of the last letter or number.
        var endCol: Int { rows[0].count }

        func position(of ch: Character) -> (row: Int, col: Int)? {
            for (row, keys) in rows.enumerated() {
                if let col = keys.firstIndex(of: ch) { return (row, col) }
            }
            return nil
        }
    }

    /// Column of the `[123]` / `[abc]` key, left of the top row.
    private static let switchCol = -1

    private var page = Page.letters
    /// nil = search screen just opened (highlight on the microphone).
    private var cursor: (row: Int, col: Int)?
    /// On the top row of letters, but not sure which key: `[abc]` doesn't reliably leave the
    /// highlight in one place. Settled with RIGHT to delete before the next letter.
    private var columnUnknown = false

    /// Opens a new, empty search from anywhere: Home, side menu, up to Search, OK.
    /// The pauses give each screen time to appear.
    static let openSearch: [KeyStep] = [
        KeyStep(code: KeyCode.home, pause: 2.0),
        KeyStep(code: KeyCode.left, pause: 1.0),
        KeyStep(code: KeyCode.up, pause: 0.6),
        KeyStep(code: KeyCode.center, pause: 2.5)
    ]

    /// Always ends on the letters page: DirecTV keeps the page when search is reopened.
    /// Returns the key presses and any characters that can't be typed (symbols, accents).
    mutating func plan(_ text: String) -> (keys: [Int], skipped: [Character]) {
        var keys: [Int] = []
        var skipped: [Character] = []

        for ch in text.lowercased() {
            if ch == " " {
                pressSpace(&keys)
                continue
            }
            let target: Page
            if Page.letters.position(of: ch) != nil {
                target = .letters
            } else if Page.numbers.position(of: ch) != nil {
                target = .numbers
            } else {
                skipped.append(ch)
                continue
            }
            switchPage(to: target, &keys)
            if let position = page.position(of: ch) {
                move(to: position, &keys)
                keys.append(KeyCode.center)
            }
        }
        switchPage(to: .letters, &keys)
        return (keys, skipped)
    }

    private mutating func switchPage(to target: Page, _ keys: inout [Int]) {
        guard target != page else { return }
        move(to: (0, Self.switchCol), &keys)
        keys.append(KeyCode.center)
        page = target
        columnUnknown = target == .letters   // on numbers, [abc] is highlighted
    }

    /// Makes the highlight's position certain.
    private mutating func settle(_ keys: inout [Int]) -> (row: Int, col: Int) {
        if columnUnknown {
            keys += Array(repeating: KeyCode.right, count: page.endCol + 3)
            cursor = (0, page.endCol)
            columnUnknown = false
        }
        if let cursor { return cursor }
        keys.append(KeyCode.down)   // microphone -> "a"
        cursor = (0, 0)
        return (0, 0)
    }

    /// Uses the on-screen Space key: fast-forward can go to a program playing in the background.
    /// RIGHT stops there, so the extra presses also correct a missed one.
    private mutating func pressSpace(_ keys: inout [Int]) {
        var pos = settle(&keys)
        if pos.col != page.endCol || pos.row != 1 {
            if pos.col == Self.switchCol {
                keys.append(KeyCode.right)
                pos.col = 0
            }
            if pos.col == page.endCol {
                keys.append(KeyCode.left)
                pos.col -= 1
            }
            if pos.row == 0 { keys.append(KeyCode.down) }
            keys += Array(repeating: KeyCode.right, count: page.endCol - pos.col + 2)
            cursor = (1, page.endCol)
        }
        keys.append(KeyCode.center)
    }

    private mutating func move(to target: (row: Int, col: Int), _ keys: inout [Int]) {
        var pos = settle(&keys)
        // Nothing is below the switch key, so step onto the grid first.
        if pos.col == Self.switchCol, target.col != Self.switchCol {
            keys.append(KeyCode.right)
            pos.col = 0
        }
        // Likewise step off delete and space.
        if pos.col == page.endCol {
            keys.append(KeyCode.left)
            pos.col -= 1
        }
        let dRow = target.row - pos.row
        let dCol = target.col - pos.col
        keys += Array(repeating: dRow > 0 ? KeyCode.down : KeyCode.up, count: abs(dRow))
        keys += Array(repeating: dCol > 0 ? KeyCode.right : KeyCode.left, count: abs(dCol))
        cursor = target
    }
}
