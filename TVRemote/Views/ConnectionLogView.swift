import SwiftUI

struct ConnectionLogView: View {
    @ObservedObject private var log = ConnectionLog.shared

    var body: some View {
        List {
            if log.entries.isEmpty {
                Text("Nothing logged yet.").foregroundStyle(.secondary)
            }
            ForEach(log.entries.reversed()) { entry in
                VStack(alignment: .leading, spacing: 2) {
                    Text(ConnectionLog.format(entry.time)).font(.caption2).foregroundStyle(.secondary)
                    Text(entry.text).font(.footnote.monospaced())
                }
                .listRowBackground(Color("CardBackground"))
            }
        }
        .scrollContentBackground(.hidden)
        .background(Color("AppBackground").ignoresSafeArea())
        .navigationTitle("Connection Log")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItemGroup(placement: .primaryAction) {
                ShareLink(item: log.text) { Label("Share", systemImage: "square.and.arrow.up") }
                    .disabled(log.entries.isEmpty)
                Button("Clear", role: .destructive) { log.clear() }
                    .disabled(log.entries.isEmpty)
            }
        }
    }
}
