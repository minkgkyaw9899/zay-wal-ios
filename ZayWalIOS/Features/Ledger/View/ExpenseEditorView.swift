import SwiftUI

/// Add or edit one expense. One primary action: Save.
struct ExpenseEditorView: View {
    @State private var model: ExpenseEditorViewModel
    let onSaved: (ExpenseResult) -> Void
    @Environment(\.dismiss) private var dismiss
    @Environment(\.locale) private var locale
    @FocusState private var amountFocused: Bool

    init(model: ExpenseEditorViewModel, onSaved: @escaping (ExpenseResult) -> Void) {
        _model = State(initialValue: model)
        self.onSaved = onSaved
    }

    var body: some View {
        NavigationStack {
            Form {
                if let error = model.error {
                    Section { banner(for: error) }
                }
                amountSection
                fundingSection
                detailsSection
            }
            .navigationTitle(model.isEditing ? "Edit expense" : "Add expense")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button("Done") { amountFocused = false }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") { save() }
                        .disabled(!model.canSave)
                }
            }
            .interactiveDismissDisabled(model.isSaving)
            .task { amountFocused = !model.isEditing }
        }
    }

    private var amountSection: some View {
        Section {
            HStack {
                TextField("Amount", text: $model.amountText)
                    .keyboardType(model.currency.minorDigits == 0 ? .numberPad : .decimalPad)
                    .font(.title2.weight(.semibold))
                    .monospacedDigit()
                    .focused($amountFocused)
                    .frame(minHeight: 44)
                Text(verbatim: model.currency.rawValue)
                    .foregroundStyle(Token.textSecondary)
            }
        } header: {
            Text("Amount")
        }
    }

    private var fundingSection: some View {
        Section {
            Picker("Paid from", selection: Binding(get: { model.fundingSource }, set: model.chooseFunding)) {
                Text("The fund").tag(FundingSource.fund)
                Text("My own pocket").tag(FundingSource.personal)
            }
            .pickerStyle(.menu)
            .frame(minHeight: 44)
        } footer: {
            switch model.fundingSource {
            case .fund:
                Text("Paid from the money collected for the house.")
            case .personal:
                Text("The payer used their own money. The fund owes it back as an Advance.")
            }
        }
    }

    private var detailsSection: some View {
        Section {
            DatePicker("Date", selection: $model.day, in: model.dayRange, displayedComponents: .date)
                .environment(\.timeZone, model.calendar.timeZone)
                .frame(minHeight: 44)
            if !model.isEditing {
                HStack(spacing: Space.m) {
                    Button("Today") { model.chooseDay(daysFromToday: 0) }
                        .tint(model.isDay(daysFromToday: 0) ? Token.primary : Token.textSecondary)
                    Button("Yesterday") { model.chooseDay(daysFromToday: -1) }
                        .tint(model.isDay(daysFromToday: -1) ? Token.primary : Token.textSecondary)
                }
                .buttonStyle(.bordered)
                .frame(minHeight: 44)
            }
            if !model.payerChoices.isEmpty {
                Picker("Paid by", selection: $model.payerID) {
                    ForEach(model.payerChoices) { member in
                        Group {
                            if member.isMe { Text("Me") } else { Text(verbatim: member.displayName) }
                        }
                        .tag(Optional(member.id))
                    }
                    if let former = model.formerPayer {
                        Text(verbatim: former.displayName).tag(Optional(former.id))
                    }
                }
                .frame(minHeight: 44)
            }
            TextField("Note (optional)", text: $model.note, axis: .vertical)
                .lineLimit(1...4)
        }
    }

    @ViewBuilder private func banner(for error: LedgerError) -> some View {
        if error == .versionConflict {
            VStack(alignment: .leading, spacing: Space.m) {
                StatusBanner(kind: .error, message: error.message)
                if let latest = model.latest {
                    LabeledContent("Now") {
                        VStack(alignment: .trailing) {
                            MoneyText(amount: latest.amount, currency: model.currency)
                            Text(latest.payer.displayName).font(.footnote).foregroundStyle(Token.textSecondary)
                        }
                    }
                    Button("Use the latest") { model.useLatest() }
                        .buttonStyle(.bordered)
                        .frame(minHeight: 44)
                    Button("Keep my changes") {
                        model.keepMine()
                        save()
                    }
                    .buttonStyle(.bordered)
                    .frame(minHeight: 44)
                } else {
                    Text("This expense was moved or deleted. Close this screen and check the day's list.")
                        .font(.footnote)
                        .foregroundStyle(Token.textSecondary)
                }
            }
        } else if case .api(let auth) = error {
            ErrorBanner(error: auth)
        } else {
            StatusBanner(kind: .error, message: error.message)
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
