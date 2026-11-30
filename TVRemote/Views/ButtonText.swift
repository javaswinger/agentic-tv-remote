import SwiftUI

extension View {
    /// Button labels never wrap: one line, shrinking slightly before truncating.
    func singleLineButton() -> some View {
        lineLimit(1).minimumScaleFactor(0.6)
    }
}
