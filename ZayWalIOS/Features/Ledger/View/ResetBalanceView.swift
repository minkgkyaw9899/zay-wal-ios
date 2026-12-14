import SwiftUI

/// Owner only (BUSINESS_LOGIC 6.3). Shows what will be cleared, says credits and debts are forgiven,
/// and needs the Space name typed exactly. The server enforces the role.
struct ResetBalanceView: View {
    let space: SpaceSummary
    let ledger: LedgerViewModel
    let onReset: () -> Void

    @State private var typedName = ""
    @State private var note = ""
    @State private var isWorking = false
    @Environment(\.dismiss) private var dismiss

    private static let noteLimit = 200

    private var canReset: Bool { typedName == space.name && !isWorking }

    var body: some View {
        Form {
            if let error = ledger.resetError {
                Section { StatusBanner(kind: .error, message: error.message) }
            }
            if let status = ledger.snapshot?.status {
                Section {
                    Group {
                        if status.isOver {
                            StatusLabel(kind: .over, amount: status.over, currency: space.currency)
                        } else {
                            StatusLabel(kind: .within, amount: status.left, currency: space.currency)
                        }
                    }
                    .fontWeight(.semibold)
                    .frame(minHeight: 44)
                } header: {
                    Text("Right now")
                } footer: {
                    Text("This is what the balance shows today. It is saved in History with the date of the reset.")
                }
            }
            Section {
                Text("Everyone's credit and what anyone owes are forgiven. The balance and each person's paid in and cost start again from zero.")
                Text("Nothing is deleted. Older entries stay in History, but can no longer be changed. A reset cannot be undone.")
            }
            .foregroundStyle(Token.textSecondary)
            Section {
                TextField("Note (optional)", text: $note, axis: .vertical)
                    .frame(minHeight: 44)
                    .onChange(of: note) { _, text in if text.count > Self.noteLimit { note = String(text.prefix(Self.noteLimit)) } }
            } header: {
                Text("Note")
            }
            Section {
                TextField("Space name", text: $typedName)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .frame(minHeight: 44)
                Button(role: .destructive) {
                    Task {
                        isWorking = true
                        defer { isWorking = false }
                        // Send the stored name. The typed text already matched it.
                        let trimmed = note.trimmingCharacters(in: .whitespacesAndNewlines)
                        if await ledger.resetBalance(confirmName: space.name, note: trimmed.isEmpty ? nil : trimmed) {
                            onReset()
                            dismiss()
                        }
                    }
                } label: {
                    if isWorking {
                        ProgressView().accessibilityLabel("Resetting")
                    } else {
                        Text("Reset balance")
                    }
                }
                .disabled(!canReset)
                .frame(minHeight: 44)
            } header: {
                Text("Type the space name to confirm")
            } footer: {
                Text("Type \(space.name) exactly to reset the balance.")
            }
        }
        .navigationTitle("Reset balance")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear { ledger.clearResetError() }
    }
}
