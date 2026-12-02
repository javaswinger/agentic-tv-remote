import SwiftUI

struct SettingsView: View {
    @ObservedObject var store: RoomStore
    @AppStorage("typingInterval") private var typingInterval = 0.12
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Form {
                Group {
                    ForEach($store.rooms) { $room in
                        Section {
                            TextField("Room name", text: $room.name)
                            LabeledContent("Samsung TV IP") {
                                TextField("e.g. 192.168.1.20", text: $room.samsungHost)
                                    .multilineTextAlignment(.trailing)
                                    .keyboardType(.numbersAndPunctuation)
                                    .autocorrectionDisabled()
                            }
                            LabeledContent("DirecTV box IP") {
                                TextField("e.g. 192.168.1.21", text: $room.directvHost)
                                    .multilineTextAlignment(.trailing)
                                    .keyboardType(.numbersAndPunctuation)
                                    .autocorrectionDisabled()
                            }
                        } header: {
                            Text(room.name.isEmpty ? "Room" : room.name)
                        } footer: {
                            Button(role: .destructive) {
                                let id = room.id
                                store.rooms.removeAll { $0.id == id }
                            } label: {
                                Text("Remove Room").font(.body).singleLineButton().frame(maxWidth: .infinity)
                            }
                            .buttonStyle(.borderedProminent)
                            .tint(.red)
                            .controlSize(.large)
                            .padding(.top, 8)
                            .padding(.bottom, 12)
                        }
                    }

                    Section {
                        Button("Add room") {
                            store.rooms.append(Room(name: "New Room", samsungHost: "", directvHost: ""))
                        }
                        .singleLineButton()
                        if RoomStore.configuredRooms != nil {
                            Button("Reload rooms from Rooms.plist") { store.reloadFromConfig() }
                                .singleLineButton()
                        }
                    }

                    Section {
                        Slider(value: $typingInterval, in: 0.06...0.4, step: 0.02)
                        Text(String(format: "%.2f seconds between presses", typingInterval))
                            .font(.footnote)
                    } header: {
                        Text("DirecTV search typing speed")
                    } footer: {
                        Text("Slow it down if letters get skipped or doubled.")
                    }

                    Section {
                        NavigationLink("Connection log") { ConnectionLogView() }
                    } footer: {
                        Text("What happened with the TV and box connections, newest first. Stays on this iPhone; share it when something odd happens.")
                    }

                    Section("Finding IP addresses") {
                        Text("Your router's app or admin page lists connected devices and their IPs. Reserve each device's address (DHCP reservation) so it never changes.")
                            .font(.footnote)
                    }
                }
                .listRowBackground(Color("CardBackground"))
            }
            .scrollContentBackground(.hidden)
            .background(Color("AppBackground").ignoresSafeArea())
            .navigationTitle("Settings")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    CloseButton { dismiss() }
                }
            }
        }
    }
}
