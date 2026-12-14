import SwiftUI

/// One day's expenses. Tap to edit. The Owner can swipe to delete (named confirmation, then Undo). An Editor
/// has no Delete until delete requests ship (BUSINESS_LOGIC 0.11).
struct DayView: View {
    let ledger: LedgerViewModel
    @State private var model: DayViewModel
    @State private var editor: ExpenseEditorViewModel?
    @State private var pendingDelete: Expense?
    @Environment(\.locale) private var locale

    init(ledger: LedgerViewModel, date: String) {
        self.ledger = ledger
        _model = State(initialValue: ledger.makeDay(date: date))
    }

    var body: some View {
        content
            .navigationTitle(ledger.calendar.label(for: model.date, locale: locale))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                if canEdit {
                    ToolbarItem(placement: .primaryAction) {
                        Button("Add expense", systemImage: "plus") { editor = ledger.makeEditor(mode: .add(day: model.date)) }
                    }
                }
            }
            .task { await model.load() }
            .refreshable { await model.load() }
            .sheet(item: $editor) { editor in
                ExpenseEditorView(model: editor) { model.saved($0) }
            }
            .confirmationDialog(
                Text("Delete \(pendingDelete.map { MoneyFormatter.string($0.amount, currency: ledger.space.currency, locale: locale) } ?? "")?"),
                isPresented: Binding(get: { pendingDelete != nil }, set: { if !$0 { pendingDelete = nil } }),
                titleVisibility: .visible, presenting: pendingDelete
            ) { expense in
                Button("Delete", role: .destructive) { Task { await model.delete(expense) } }
            } message: { expense in
                if let note = expense.note {
                    Text(verbatim: note)
                }
            }
            .safeAreaInset(edge: .bottom) { undoBar }
    }

    @ViewBuilder private var content: some View {
        if !model.hasLoaded {
            if let error = model.error {
                VStack(spacing: Space.l) {
                    errorBanner(error)
                    Button("Try again") { Task { await model.load() } }
                        .buttonStyle(.glass)
                        .controlSize(.large)
                }
                .padding(Space.xl)
                .frame(maxHeight: .infinity, alignment: .top)
            } else {
                ProgressView().accessibilityLabel("Loading")
            }
        } else {
            List {
                if let error = model.error ?? model.summaryError {
                    errorBanner(error)
                }
                summarySection
                expensesSection
                attendanceSection
            }
        }
    }

    /// The day's total and each present person's part. Informational: the week share uses person-days (7.2).
    @ViewBuilder private var summarySection: some View {
        if let day = model.summary {
            Section {
                LabeledContent("Day total") { MoneyText(amount: day.total, currency: ledger.space.currency) }
                    .frame(minHeight: 44)
                LabeledContent("Present") {
                    Text("\(day.presentCount) of \(day.members.count)").monospacedDigit()
                }
                .frame(minHeight: 44)
                LabeledContent("About per person") {
                    if day.presentCount > 0 {
                        MoneyText(amount: day.perPerson, currency: ledger.space.currency)
                    } else {
                        Text("Nobody was marked present")
                    }
                }
                .frame(minHeight: 44)
            } footer: {
                Text("This is the day's cost split by who was there. Your total for the week uses each person's days present across the whole week.")
            }
        }
    }

    private var expensesSection: some View {
        Section {
            if model.expenses.isEmpty {
                VStack(alignment: .leading, spacing: Space.m) {
                    if canEdit {
                        Text("Nothing recorded for this day. Add what was bought so everyone can see it.")
                    } else {
                        Text("Nothing was spent on this day.")
                    }
                    if canEdit {
                        Button("Add expense") { editor = ledger.makeEditor(mode: .add(day: model.date)) }
                            .buttonStyle(.glassProminent)
                            .controlSize(.large)
                    }
                }
                .foregroundStyle(Token.textSecondary)
            } else {
                ForEach(model.expenses) { expense in row(expense) }
            }
        } header: {
            Text("Expenses")
        } footer: {
            if ledger.canEdit, !ledger.isEditable(model.date) {
                Text("This day is too old to change. You can edit this month and last month.")
            }
        }
    }

    /// Older than last month, or before the last reset: shown but not changed (6.4).
    private var canEdit: Bool { ledger.canEdit && ledger.isEditable(model.date) }

    @ViewBuilder private var attendanceSection: some View {
        if let day = model.summary {
            Section {
                ForEach(day.members) { entry in
                    Toggle(isOn: Binding(
                        get: { entry.present },
                        set: { present in Task { await model.setPresent(present, memberID: entry.id) } }
                    )) {
                        VStack(alignment: .leading, spacing: Space.xs) {
                            if entry.isMe { Text("\(entry.displayName) (you)") } else { Text(verbatim: entry.displayName) }
                            if entry.present {
                                Text("\(MoneyFormatter.string(entry.share, currency: ledger.space.currency, locale: locale)) for this day")
                                    .monospacedDigit()
                                    .font(.footnote)
                                    .foregroundStyle(Token.textSecondary)
                            } else {
                                Text("Not counted for this day")
                                    .font(.footnote)
                                    .foregroundStyle(Token.textSecondary)
                            }
                        }
                    }
                    .frame(minHeight: 44)
                    .disabled(!canEdit || model.isUpdatingAttendance)
                }
            } header: {
                Text("Who was there")
            } footer: {
                if canEdit {
                    Text("Switch someone off if they were not there. They will not pay for this day.")
                }
            }
        }
    }

    @ViewBuilder private func row(_ expense: Expense) -> some View {
        let currency = ledger.space.currency
        if canEdit {
            Button { editor = ledger.makeEditor(mode: .edit(expense)) } label: {
                ExpenseRow(expense: expense, currency: currency)
            }
            .foregroundStyle(Token.textPrimary)
            .swipeActions {
                if ledger.canDeleteExpense {
                    Button("Delete", systemImage: "trash", role: .destructive) { pendingDelete = expense }
                }
            }
        } else {
            ExpenseRow(expense: expense, currency: currency)
        }
    }

    @ViewBuilder private func errorBanner(_ error: LedgerError) -> some View {
        if case .api(let auth) = error {
            ErrorBanner(error: auth)
        } else {
            StatusBanner(kind: .error, message: error.message)
        }
    }

    @ViewBuilder private var undoBar: some View {
        if let gone = model.deleted {
            HStack(spacing: Space.m) {
                Text("Expense deleted")
                Button("Undo") { Task { await model.undoDelete() } }
                    .fontWeight(.semibold)
                    .frame(minWidth: 44, minHeight: 44)
            }
            .padding(.horizontal, Space.l)
            .glassEffect()
            .padding(.bottom, Space.s)
            .task(id: gone.id) {
                var message: LocalizedStringResource = "Expense deleted"
                message.locale = locale
                AccessibilityNotification.Announcement(String(localized: message)).post()
                try? await Task.sleep(for: .seconds(6))
                model.dismissUndo()
            }
            .accessibilityElement(children: .contain)
        }
    }
}
