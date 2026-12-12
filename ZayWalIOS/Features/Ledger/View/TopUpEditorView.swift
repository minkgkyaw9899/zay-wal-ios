import SwiftUI

/// A collector records cash received from a member.
struct TopUpEditorView: View {
    @State private var model: TopUpEditorViewModel
    let onSaved: (TopUpResult) -> Void
    @Environment(\.dismiss) private var dismiss
    @FocusState private var amountFocused: Bool

    init(model: TopUpEditorViewModel, onSaved: @escaping (TopUpResult) -> Void) {
        _model = State(initialValue: model)
        self.onSaved = onSaved
    }

    var body: some View {
        NavigationStack {
            Form {
                if let error = model.error {
                    Section {
                        if case .api(let auth) = error { ErrorBanner(error: auth) } else { StatusBanner(kind: .error, message: error.message) }
                    }
                }
                Section {
                    Picker("From", selection: $model.memberID) {
                        ForEach(model.members) { member in
                            Group {
                                if member.isMe { Text("Me") } else { Text(verbatim: member.displayName) }
                            }
                            .tag(Optional(member.id))
                        }
                    }
                    .frame(minHeight: 44)
                    HStack {
                        TextField("Amount", text: $model.amountText)
                            .keyboardType(model.currency.minorDigits == 0 ? .numberPad : .decimalPad)
                            .font(.title2.weight(.semibold))
                            .monospacedDigit()
                            .focused($amountFocused)
                            .frame(minHeight: 44)
                        Text(verbatim: model.currency.rawValue).foregroundStyle(Token.textSecondary)
                    }
                    DatePicker("Date", selection: $model.day, in: model.dayRange, displayedComponents: .date)
                        .environment(\.timeZone, model.calendar.timeZone)
                        .frame(minHeight: 44)
                } footer: {
                    Text("Record cash you received in person. Money first repays anything the fund owes, then goes into the fund. Nothing moves in the app.")
                }
            }
            .navigationTitle("Record top-up")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button("Done") { amountFocused = false }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") { save() }.disabled(!model.canSave)
                }
            }
            .interactiveDismissDisabled(model.isSaving)
            .task { amountFocused = true }
        }
    }

    private func save() {
        Task {
            if let result = await model.save() {
                onSaved(result)
                dismiss()
            }
        }
    }
}
