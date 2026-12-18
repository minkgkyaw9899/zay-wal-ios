import SwiftUI

/// The ledger home of a Space: the cost status on top, then four top tabs
/// (Daily spend, Top-up, History, Settings).
struct SpaceDetailView: View {
    let repository: any SpaceRepository
    /// Called after the user leaves or deletes the space, so Home drops it.
    let onRemoved: (String) -> Void

    @State private var space: SpaceSummary
    @State private var model: LedgerViewModel
    @State private var membership: MembershipViewModel
    @State private var tab: LedgerTab = .daily
    @State private var isInviting = false
    @State private var editor: ExpenseEditorViewModel?
    @State private var topUpEditor: TopUpEditorViewModel?
    @State private var selectedDay: DayRoute?
    @Environment(\.dismiss) private var dismiss

    init(
        space: SpaceSummary, repository: any SpaceRepository, ledger: any LedgerRepository,
        membership: any MembershipRepository, onChanged: @escaping (SpaceSummary) -> Void, onRemoved: @escaping (String) -> Void
    ) {
        self.repository = repository
        self.onRemoved = onRemoved
        _space = State(initialValue: space)
        let model = LedgerViewModel(space: space, repository: ledger)
        _model = State(initialValue: model)
        _membership = State(initialValue: MembershipViewModel(
            space: space, repository: membership, onSpaceChanged: onChanged,
            onExpenseDeleted: model.refreshAfterExpenseDelete))
    }

    var body: some View {
        content
            // The name sits in the bar right behind the back icon. A large title next to a pinned tab strip
            // reserved empty space and never drew, so the name is a leading toolbar item instead.
            .navigationTitle("")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Text(verbatim: space.name)
                        .font(Typeface.headline)
                        .lineLimit(1)
                        // Ask for the natural width (the bar gives this item almost none), capped so a long name
                        // ends in "..." before it reaches the add button.
                        .frame(maxWidth: 220, alignment: .leading)
                        .fixedSize(horizontal: true, vertical: false)
                        .accessibilityAddTraits(.isHeader)
                }
                .sharedBackgroundVisibility(.hidden)
                if model.canEdit, model.snapshot != nil {
                    ToolbarItem(placement: .primaryAction) {
                        Button("Add expense", systemImage: "plus") { addExpense(on: model.calendar.today()) }
                    }
                }
            }
            .navigationDestination(for: DayRoute.self) { DayView(ledger: model, membership: membership, date: $0.date) }
            .navigationDestination(item: $selectedDay) { DayView(ledger: model, membership: membership, date: $0.date) }
            .task { await model.load() }
            .onChange(of: membership.space) { _, updated in
                space = updated
                model.update(space: updated)
            }
            .sheet(isPresented: $isInviting) { InviteView(space: space, repository: repository) }
            .sheet(item: $editor) { editor in
                ExpenseEditorView(model: editor) { model.apply($0.summary) }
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
                    CostStatusCard(summary: snapshot, currency: space.currency, calendar: model.calendar)
                }
                .listRowBackground((snapshot.status.isOver ? Token.over : Token.within).opacity(0.12))
                switch tab {
                case .daily:
                    DailyTab(
                        ledger: model, snapshot: snapshot,
                        onOpenDay: { selectedDay = DayRoute(date: $0) }, onQuickAdd: { addExpense(on: $0) })
                case .topUp:
                    PeopleTab(ledger: model, snapshot: snapshot) { topUpEditor = model.makeTopUpEditor() }
                case .history:
                    HistoryTab(ledger: model, snapshot: snapshot)
                case .activity:
                    ActivityTab(ledger: model, onOpenDaily: { tab = .daily })
                case .settings:
                    SettingsTab(
                        space: space, ledger: model, membership: membership,
                        onInvite: { isInviting = true }, onRemoved: removed, onReset: { tab = .daily })
                }
            }
            .refreshable { await model.load() }
            .safeAreaInset(edge: .top, spacing: 0) { LedgerTabStrip(selection: $tab) }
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

    @ViewBuilder private func errorBanner(_ error: LedgerError) -> some View {
        if case .api(let auth) = error {
            ErrorBanner(error: auth)
        } else {
            StatusBanner(kind: .error, message: error.message)
        }
    }

    private func addExpense(on day: String) {
        editor = model.makeEditor(mode: .add(day: day))
    }

    private func removed() {
        onRemoved(space.id)
        dismiss()
    }
}
