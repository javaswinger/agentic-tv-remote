import SwiftUI

struct PairingView: View {
    let host: String
    var onPaired: () -> Void

    @StateObject private var pairing = AndroidTVPairing()
    @State private var code = ""
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Form {
                Group {
                    Section {
                        Text("Switch the TV to the DirecTV box, then tap Start pairing. A 6-character code will appear on the TV.")
                    }
                    Section {
                        switch pairing.phase {
                        case .idle:
                            Button("Start pairing") { pairing.start(host: host) }
                                .singleLineButton()
                        case .connecting:
                            ProgressView("Connecting…")
                        case .enterCode:
                            TextField("Code shown on the TV", text: $code)
                                .textInputAutocapitalization(.characters)
                                .autocorrectionDisabled()
                                .font(.title2.monospaced())
                            Button("Pair") { pairing.submit(code: code) }
                                .singleLineButton()
                                .disabled(code.count != 6)
                        case .verifying:
                            ProgressView("Checking…")
                        case .paired:
                            Label("Paired", systemImage: "checkmark.circle.fill")
                                .foregroundStyle(.green)
                            Button("Done") {
                                onPaired()
                                dismiss()
                            }
                            .singleLineButton()
                        }
                    }
                    if let error = pairing.errorMessage {
                        Section {
                            Text(error).foregroundStyle(Color("ErrorText"))
                        }
                    }
                }
                .listRowBackground(Color("CardBackground"))
            }
            .scrollContentBackground(.hidden)
            .background(Color("AppBackground").ignoresSafeArea())
            .navigationTitle("Pair DirecTV box")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    CloseButton {
                        pairing.cancel()
                        dismiss()
                    }
                }
            }
        }
    }
}
