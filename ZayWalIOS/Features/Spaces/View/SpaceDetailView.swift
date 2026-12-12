import SwiftUI

/// The ledger home of a Space: cost status, my total, daily spend, members and invite.
struct SpaceDetailView: View {
    let space: SpaceSummary
    let repository: any SpaceRepository
    @State private var model: LedgerViewModel
    @State private var isInviting = false
    @State private var editor: ExpenseEditorViewModel?
    @State private var topUpEditor: TopUpEditorViewModel?
    @State private var selectedDay: DayRoute?
    @Environment(\.locale) private var locale

    private struct DayRoute: Hashable { let date: String }

    init(space: SpaceSummary, repository: any SpaceRepository, ledger: any LedgerRepository) {
        self.space = space
        self.repository = repository
        _model = State(initialValue: LedgerViewModel(space: space, repository: ledger))
    }

    var body: some View {
        content
            .navigationTitle(space.name)
            .navigationBarTitleDisplayMode(.large)
            .toolbar {
                if model.canEdit, model.snapshot != nil {
                    ToolbarItem(placement: .primaryAction) {
                        Button("Add expense", systemImage: "plus") { addExpense() }
                    }
                }
            }
            .navigationDestination(for: DayRoute.self) { DayView(ledger: model, date: $0.date) }
            .navigationDestination(item: $selectedDay) { DayView(ledger: model, date: $0.date) }
            .task { await model.load() }
            .sheet(isPresented: $isInviting) { InviteView(space: space, repository: repository) }
            .sheet(item: $editor) { editor in
                ExpenseEditorView(model: editor) { model.apply($0.cycle) }
            }
            .sheet(item: $topUpEditor) { editor in
                TopUpEditorView(model: editor) { model.topUpRecorded($0) }
            }
    }

    @ViewBuilder private var content: some View {
        if let snapshot = model.snapshot {
            List {
                if let error = model.error { errorBanner(error) }
                Section {
                    CostStatusCard(status: snapshot.status, cycle: snapshot.cycle, currency: space.currency, calendar: model.calendar)
                }
                .listRowBackground((snapshot.status.isOver ? Token.over : Token.within).opacity(0.12))
                fundSection(snapshot.status)
                mineSection(snapshot.me)
                daysSection(snapshot)
                Section {
                    NavigationLink {
                        MembersView(ledger: model)
                    } label: {
                        LabeledContent("Members") { Text("\(space.memberCount)").monospacedDigit() }
                            .frame(minHeight: 44)
                    }
                    if space.role.canInvite {
                        Button("Invite members", systemImage: "person.badge.plus") { isInviting = true }
                            .frame(minHeight: 44)
                    }
                } footer: {
                    if space.role.canInvite { Text("Members you invite join as Editors.") }
                }
            }
            .refreshable { await model.load() }
        } else if let error = model.error {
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
    }

    /// The breakdown from BUSINESS_LOGIC 7.5, so the user sees why the number is what it is.
    private func mineSection(_ mine: CycleSnapshot.Mine) -> some View {
        Section {
            LabeledContent("Your cost") { MoneyText(amount: mine.yourCost, currency: space.currency) }
                .frame(minHeight: 44)
            LabeledContent("Paid in so far") { MoneyText(amount: mine.paidIn, currency: space.currency) }
                .frame(minHeight: 44)
            Group {
                if mine.overBy > 0 {
                    StatusLabel(kind: .over, amount: mine.overBy, currency: space.currency)
                } else {
                    StatusLabel(kind: .within, amount: mine.credit, currency: space.currency)
                }
            }
            .fontWeight(.semibold)
            .frame(minHeight: 44)
            NavigationLink("How is this worked out?") {
                BreakdownView(mine: mine, currency: space.currency)
            }
            .frame(minHeight: 44)
        } header: {
            Text("You")
        } footer: {
            Text("Your cost is your share of this week's spending, by the days you were present. The app only records. The collector holds the cash.")
        }
    }

    /// What was collected, with a way to see and record top-ups (collectors only record).
    private func fundSection(_ status: CycleSnapshot.Status) -> some View {
        Section {
            LabeledContent("Collected this week") { MoneyText(amount: status.available, currency: space.currency) }
                .frame(minHeight: 44)
            NavigationLink("Top-ups") { TopUpsView(ledger: model) }
                .frame(minHeight: 44)
            if model.isCollector {
                Button("Record top-up", systemImage: "banknote") { topUpEditor = model.makeTopUpEditor() }
                    .frame(minHeight: 44)
            }
        } header: {
            Text("Fund")
        } footer: {
            if !model.isCollector, model.me != nil {
                Text("Only a collector records the cash members hand over.")
            }
        }
    }

    private func daysSection(_ snapshot: CycleSnapshot) -> some View {
        Section {
            DatePicker(
                "Open a day",
                selection: Binding(
                    get: { pickerDay(snapshot) },
                    set: { selectedDay = DayRoute(date: model.calendar.day(from: $0)) }),
                in: pickerRange(snapshot), displayedComponents: .date
            )
            .environment(\.timeZone, model.calendar.timeZone)
            .frame(minHeight: 44)
            ForEach(model.dayRows) { day in
                NavigationLink(value: DayRoute(date: day.date)) {
                    HStack {
                        VStack(alignment: .leading, spacing: Space.xs) {
                            Text(model.calendar.label(for: day.date, locale: locale))
                            if day.count > 0 {
                                Text("\(day.count) expenses")
                                    .font(.footnote)
                                    .foregroundStyle(Token.textSecondary)
                            } else {
                                Text("Nothing recorded")
                                    .font(.footnote)
                                    .foregroundStyle(Token.textSecondary)
                            }
                        }
                        Spacer(minLength: Space.s)
                        MoneyText(amount: day.total, currency: space.currency)
                    }
                    .frame(minHeight: 44)
                    .accessibilityElement(children: .combine)
                }
            }
        } header: {
            Text("Daily spend")
        } footer: {
            if model.canEdit {
                Text("Forgot a day? Open it from the list or the date picker and add what was bought.")
            }
        }
    }

    private func pickerRange(_ snapshot: CycleSnapshot) -> ClosedRange<Date> {
        let start = model.calendar.date(from: snapshot.cycle.startDate) ?? .now
        let end = model.calendar.date(from: snapshot.cycle.endDate) ?? .now
        return min(start, end)...max(start, end)
    }

    private func pickerDay(_ snapshot: CycleSnapshot) -> Date {
        let range = pickerRange(snapshot)
        let today = model.calendar.date(from: model.calendar.today()) ?? .now
        return min(max(today, range.lowerBound), range.upperBound)
    }

    @ViewBuilder private func errorBanner(_ error: LedgerError) -> some View {
        if case .api(let auth) = error {
            ErrorBanner(error: auth)
        } else {
            StatusBanner(kind: .error, message: error.message)
        }
    }

    private func addExpense() {
        editor = model.makeEditor(mode: .add(day: model.calendar.today()))
    }
}
