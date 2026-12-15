import SwiftUI

/// Daily spend: every day of the month with its total, a filter, a date picker and a quick add per day.
struct DailyTab: View {
    let ledger: LedgerViewModel
    let snapshot: LedgerSummary
    let onOpenDay: (String) -> Void
    let onQuickAdd: (String) -> Void

    @State private var model: DailyViewModel
    @State private var isChoosingRange = false
    @Environment(\.locale) private var locale

    private struct ReloadKey: Hashable {
        let filter: DayFilter
        let snapshot: LedgerSummary
        let refresh: Int
    }

    init(ledger: LedgerViewModel, snapshot: LedgerSummary, onOpenDay: @escaping (String) -> Void, onQuickAdd: @escaping (String) -> Void) {
        self.ledger = ledger
        self.snapshot = snapshot
        self.onOpenDay = onOpenDay
        self.onQuickAdd = onQuickAdd
        _model = State(initialValue: ledger.makeDaily())
    }

    var body: some View {
        Group {
            filterSection
            totalSection
            daysSection
        }
        .task(id: ReloadKey(filter: model.filter, snapshot: snapshot, refresh: ledger.refreshCount)) { await model.load(in: snapshot.period) }
        .sheet(isPresented: $isChoosingRange) {
            DateRangeSheet(
                calendar: ledger.calendar, earliest: ledger.calendar.addingDays(-730, to: ledger.calendar.today()),
                maxDays: 62, initial: initialRange
            ) { model.filter.period = .range(from: $0, to: $1) }
        }
    }

    private var filterSection: some View {
        Section {
            ScrollView(.horizontal) {
                HStack(spacing: Space.s) {
                    periodMenu
                    payerMenu
                    if model.filter.isActive {
                        Button("Clear filter", systemImage: "xmark.circle") { model.clearFilter() }
                            .buttonStyle(.plain)
                            .foregroundStyle(Token.primary)
                            .frame(minHeight: 44)
                    }
                }
            }
            .scrollIndicators(.hidden)
            .listRowInsets(EdgeInsets(top: Space.xs, leading: Space.l, bottom: Space.xs, trailing: Space.l))
        }
    }

    private var periodMenu: some View {
        Menu {
            Picker("Period", selection: $model.filter.period) {
                Text("This month").tag(DayFilter.Period.thisMonth)
                Text("Last month").tag(DayFilter.Period.lastMonth)
                Text("Last 7 days").tag(DayFilter.Period.last7Days)
            }
            Button("Choose dates", systemImage: "calendar") { isChoosingRange = true }
        } label: {
            chip(systemImage: "calendar") {
                switch model.filter.period {
                case .thisMonth: Text("This month")
                case .lastMonth: Text("Last month")
                case .last7Days: Text("Last 7 days")
                case .range(let from, let to):
                    Text("\(ledger.calendar.label(for: from, locale: locale)) to \(ledger.calendar.label(for: to, locale: locale))")
                }
            }
        }
    }

    private var payerMenu: some View {
        Menu {
            Picker("Paid by", selection: $model.filter.payerID) {
                Text("Everyone").tag(String?.none)
                ForEach(ledger.members) { member in
                    Group {
                        if member.isMe { Text("Me") } else { Text(verbatim: member.displayName) }
                    }
                    .tag(Optional(member.id))
                }
            }
        } label: {
            chip(systemImage: "person") {
                if let id = model.filter.payerID, let member = ledger.members.first(where: { $0.id == id }) {
                    if member.isMe { Text("Paid by me") } else { Text("Paid by \(member.displayName)") }
                } else {
                    Text("Everyone")
                }
            }
        }
    }

    private func chip<Label: View>(systemImage: String, @ViewBuilder _ text: () -> Label) -> some View {
        HStack(spacing: Space.xs) {
            Image(systemName: systemImage).accessibilityHidden(true)
            text()
            Image(systemName: "chevron.down").font(.caption2).accessibilityHidden(true)
        }
        .font(.subheadline)
        .foregroundStyle(Token.textPrimary)
        .padding(.horizontal, Space.m)
        .frame(minHeight: 44)
        .background(Token.surface, in: .capsule)
    }

    private var totalSection: some View {
        Section {
            DatePicker(
                "Open a day",
                selection: Binding(get: { pickerDay }, set: { onOpenDay(ledger.calendar.day(from: $0)) }),
                in: pickerRange, displayedComponents: .date
            )
            .environment(\.timeZone, ledger.calendar.timeZone)
            .frame(minHeight: 44)
            Group {
                if model.filter.isActive {
                    LabeledContent("Total for this filter") { MoneyText(amount: model.total, currency: ledger.space.currency) }
                } else {
                    LabeledContent("Total shown") { MoneyText(amount: model.total, currency: ledger.space.currency) }
                }
            }
            .fontWeight(.semibold)
            .frame(minHeight: 44)
        } footer: {
            if model.filter.isActive {
                Text("A filter only changes what you see here. The balance above stays the same.")
            } else if ledger.canEdit {
                Text("Forgot a day? Tap + on that day, or pick it above, and add what was bought.")
            }
        }
    }

    @ViewBuilder private var daysSection: some View {
        Section {
            if let error = model.error {
                if case .api(let auth) = error { ErrorBanner(error: auth) } else { StatusBanner(kind: .error, message: error.message) }
                Button("Try again") { Task { await model.load(in: snapshot.period) } }
                    .frame(minHeight: 44)
            }
            if !model.hasLoaded, model.error == nil {
                ProgressView().accessibilityLabel("Loading")
            } else if model.hasLoaded, model.days.isEmpty {
                Text("No days to show for this filter. Try a different period.")
                    .foregroundStyle(Token.textSecondary)
            }
            ForEach(model.days) { day in
                HStack(spacing: Space.s) {
                    NavigationLink(value: DayRoute(date: day.date)) {
                        TrailingValueRow {
                            VStack(alignment: .leading, spacing: Space.xs) {
                                Text(ledger.calendar.label(for: day.date, locale: locale))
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
                        } trailing: {
                            MoneyText(amount: day.total, currency: ledger.space.currency)
                        }
                        .frame(minHeight: 44)
                        .accessibilityElement(children: .combine)
                    }
                    .navigationLinkIndicatorVisibility(.hidden)
                    if ledger.canEdit, ledger.isEditable(day.date) {
                        Button { onQuickAdd(day.date) } label: {
                            Image(systemName: "plus.circle.fill")
                                .font(.title2)
                                .frame(minWidth: 44, minHeight: 44)
                        }
                        .buttonStyle(.borderless)
                        .accessibilityLabel("Add expense for \(ledger.calendar.label(for: day.date, locale: locale))")
                    }
                }
            }
        } header: {
            Text("Daily spend")
        }
    }

    /// Only days inside the edit window can be opened from the picker (6.4).
    private var pickerRange: ClosedRange<Date> {
        let start = ledger.calendar.date(from: snapshot.period.editableFrom) ?? .now
        let end = ledger.calendar.date(from: ledger.calendar.today()) ?? .now
        return min(start, end)...max(start, end)
    }

    private var pickerDay: Date { pickerRange.upperBound }

    private var initialRange: (from: String, to: String) {
        if case .range(let first, let last) = model.filter.period { return (first, last) }
        let bounds = model.bounds(in: snapshot.period)
        return (bounds.from, bounds.to)
    }
}
