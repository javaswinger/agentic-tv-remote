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
            .toolbar {
                ToolbarItem(placement: .principal) {
                    Picker("Room", selection: $selected) {
                        ForEach(store.rooms.indices, id: \.self) { i in
                            Text(store.rooms[i].name).tag(i)
                        }
                    }
                    .pickerStyle(.segmented)
                    .frame(maxWidth: 280)
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button { showSettings = true } label: { Image(systemName: "gearshape") }
                }
            }
            .navigationBarTitleDisplayMode(.inline)
            .sheet(isPresented: $showSettings) {
                SettingsView(store: store)
            }
        }
    }
}
