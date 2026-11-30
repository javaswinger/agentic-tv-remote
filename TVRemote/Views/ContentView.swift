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
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Color("AppBackground").ignoresSafeArea())
            .toolbar(.hidden, for: .navigationBar)
            .safeAreaInset(edge: .top, spacing: 0) { topBar }
            .onAppear { selected = roomSelection(selected, from: [], to: store.rooms) }
            .onChange(of: store.rooms) { old, new in
                selected = roomSelection(selected, from: old, to: new)
            }
            .sheet(isPresented: $showSettings) {
                SettingsView(store: store)
            }
        }
    }

    /// Full-width room menu, which also holds Settings.
    private var topBar: some View {
        Menu {
            Picker("Room", selection: $selected) {
                ForEach(store.rooms.indices, id: \.self) { i in
                    Text(roomName(i)).tag(i)
                }
            }
            .pickerStyle(.inline)
            Divider()
            Button { showSettings = true } label: { Label("Settings", systemImage: "gearshape") }
        } label: {
            HStack(spacing: 6) {
                Text(roomName(selected)).fontWeight(.semibold).singleLineButton()
                Image(systemName: "chevron.down").font(.caption.weight(.semibold))
            }
            .foregroundStyle(Color.primary)
            .padding(.horizontal, 16)
            .frame(maxWidth: .infinity, minHeight: 44)
            .background(Color("ButtonFill"), in: Capsule())
            .contentShape(Capsule())
        }
        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
        .accessibilityLabel("Room, \(roomName(selected))")
        .accessibilityHint("Choose a room or open Settings")
        .padding(.horizontal)
        .padding(.vertical, 4)
        .background(Color("AppBackground"))
    }

    private func roomName(_ i: Int) -> String {
        guard store.rooms.indices.contains(i) else { return "Room" }
        let name = store.rooms[i].name
        return name.isEmpty ? "Room" : name
    }
}
