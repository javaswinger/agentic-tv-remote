import SwiftUI

/// The app's own icon, or its name if the icon wasn't downloaded. Always square.
struct AppIcon: View {
    let app: BoxApp

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 14, style: .continuous)
        Color("ButtonFill")
            .aspectRatio(1, contentMode: .fit)
            .overlay {
                if let image = UIImage(named: app.icon) {
                    Image(uiImage: image).resizable().scaledToFill()
                } else {
                    Text(app.name).font(.footnote.weight(.medium)).singleLineButton().padding(3)
                }
            }
            .clipShape(shape)
            .overlay(shape.strokeBorder(Color.primary.opacity(0.18), lineWidth: 1))  // edge for white or black icons
    }
}
