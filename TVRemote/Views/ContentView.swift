import SwiftUI

struct ContentView: View {
    @StateObject private var store = RoomStore()
    @AppStorage("selectedRoom") private var selected = 0
    @State private var showSettings = false

    var body: some View {
        NavigationStack {
            Group {
                if showSettings {
                    Color.clear  // pause connections while editing settings
                } else if store.rooms.indices.contains(selected) {
                    RemoteView(room: store.rooms[selected])
                        .id(store.rooms[selected])
                } else {
                    ContentUnavailableView("No rooms", systemImage: "tv",
                                           description: Text("Add a room in Settings."))
                }
            }
            .toolbar(.hidden, for: .navigationBar)
            .safeAreaInset(edge: .top, spacing: 0) { topBar }
            .sheet(isPresented: $showSettings) {
                SettingsView(store: store)
            }
        }
    }

    /// Room picker and settings. Not in the navigation bar, which squeezes the segments.
    private var topBar: some View {
        HStack(spacing: 12) {
            Picker("Room", selection: $selected) {
                ForEach(store.rooms.indices, id: \.self) { i in
                    Text(store.rooms[i].name).tag(i)
                }
            }
            .pickerStyle(.segmented)

            Button { showSettings = true } label: {
                Image(systemName: "gearshape").font(.title3).frame(width: 44, height: 44)
            }
            .accessibilityLabel("Settings")
        }
        .padding(.leading)
        .padding(.trailing, 8)
        .padding(.vertical, 4)
        .background(.bar)
    }
}
