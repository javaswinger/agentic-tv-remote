import SwiftUI

extension View {
    /// Button labels never wrap: one line, shrinking slightly before truncating.
    func singleLineButton() -> some View {
        lineLimit(1).minimumScaleFactor(0.6)
    }
}

/// Dims a picture button while it's pressed.
struct IconButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.opacity(configuration.isPressed ? 0.6 : 1)
    }
}

/// Teal-tinted button (the system bordered style is gray, which looks muddy on teal).
struct SoftButtonStyle<S: InsettableShape>: ButtonStyle {
    let shape: S

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .foregroundStyle(Color.accentColor)
            .background(Color("ButtonFill"), in: shape)
            .contentShape(shape)
            .opacity(configuration.isPressed ? 0.6 : 1)
    }
}

/// The standard close button for a sheet: the system ✕ on iOS 26 and later, "Done" before that.
struct CloseButton: View {
    let action: () -> Void

    var body: some View {
        if #available(iOS 26.0, *) {
            Button(role: .close, action: action)
        } else {
            Button("Done", action: action)
        }
    }
}
