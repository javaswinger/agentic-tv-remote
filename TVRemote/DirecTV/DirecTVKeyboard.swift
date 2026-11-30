import Foundation

/// Plans remote presses to "type" on DirecTV's on-screen search keyboard:
///
///   [123] a b c d e f g h i j k l m [⌫ = rewind]
///         n o p q r s t u v w x y z [␣ = fast-forward]
///
/// When the search screen opens, the highlight is on the microphone; one DOWN lands on "a".
struct DirecTVKeyboard {
    private static let rows: [[Character]] = [Array("abcdefghijklm"), Array("nopqrstuvwxyz")]

    /// nil = search screen just opened (highlight on the microphone).
    private var cursor: (row: Int, col: Int)?

    mutating func reset() {
        cursor = nil
    }

    /// Returns the key presses and any characters that can't be typed yet (digits, symbols).
    mutating func plan(_ text: String) -> (keys: [Int], skipped: [Character]) {
        var keys: [Int] = []
        var skipped: [Character] = []

        for ch in text.lowercased() {
            if ch == " " {
                keys.append(KeyCode.fastForward)
                continue
            }
            guard let row = Self.rows.firstIndex(where: { $0.contains(ch) }),
                  let col = Self.rows[row].firstIndex(of: ch) else {
                skipped.append(ch)
                continue
            }
            var pos: (row: Int, col: Int)
            if let current = cursor {
                pos = current
            } else {
                keys.append(KeyCode.down)   // microphone -> "a"
                pos = (0, 0)
            }
            let dRow = row - pos.row
            let dCol = col - pos.col
            keys += Array(repeating: dRow > 0 ? KeyCode.down : KeyCode.up, count: abs(dRow))
            keys += Array(repeating: dCol > 0 ? KeyCode.right : KeyCode.left, count: abs(dCol))
            keys.append(KeyCode.center)
            cursor = (row, col)
        }
        return (keys, skipped)
    }
}
