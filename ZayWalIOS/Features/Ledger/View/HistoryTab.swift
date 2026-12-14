import SwiftUI

/// History of the whole Space for a date range, grouped by week, month or year (BUSINESS_LOGIC 6.7).
struct HistoryTab: View {
    let ledger: LedgerViewModel
    let snapshot: LedgerSummary

    @State private var model: HistoryViewModel
    @State private var isChoosingRange = false
    @Environment(\.locale) private var locale

    private struct ReloadKey: Hashable {
        let range: HistoryRange
        let group: HistoryGroup
        let snapshot: LedgerSummary
        let refresh: Int
    }

    init(ledger: LedgerViewModel, snapshot: LedgerSummary) {
        self.ledger = ledger
        self.snapshot = snapshot
        _model = State(initialValue: ledger.makeHistory())
    }

    var body: some View {
        Group {
            filterSection
            totalSection
            rowsSection
        }
        .task(id: ReloadKey(range: model.range, group: model.group, snapshot: snapshot, refresh: ledger.refreshCount)) { await model.load() }
        .sheet(isPresented: $isChoosingRange) {
            DateRangeSheet(
                calendar: ledger.calendar, earliest: ledger.calendar.addingDays(-1_095, to: ledger.calendar.today()),
                maxDays: 1_096, initial: model.bounds
            ) { model.range.preset = .custom(from: $0, to: $1) }
        }
    }

    private var filterSection: some View {
        Section {
            ScrollView(.horizontal) {
                HStack(spacing: Space.s) {
                    rangeMenu
                    groupMenu
                }
            }
            .scrollIndicators(.hidden)
            .listRowInsets(EdgeInsets(top: Space.xs, leading: Space.l, bottom: Space.xs, trailing: Space.l))
        }
    }

    private var rangeMenu: some View {
        Menu {
            Picker("Dates", selection: $model.range.preset) {
                Text("This month").tag(HistoryRange.Preset.thisMonth)
                Text("Last month").tag(HistoryRange.Preset.lastMonth)
                Text("Last 3 months").tag(HistoryRange.Preset.last3Months)
                Text("This year").tag(HistoryRange.Preset.thisYear)
            }
            Button("Choose dates", systemImage: "calendar") { isChoosingRange = true }
        } label: {
            chip(systemImage: "calendar") {
                switch model.range.preset {
                case .thisMonth: Text("This month")
                case .lastMonth: Text("Last month")
                case .last3Months: Text("Last 3 months")
                case .thisYear: Text("This year")
                case .custom(let from, let to):
                    Text("\(ledger.calendar.label(for: from, locale: locale)) to \(ledger.calendar.label(for: to, locale: locale))")
                }
            }
        }
    }

    private var groupMenu: some View {
        Menu {
            Picker("Group by", selection: $model.group) {
                Text("Weeks").tag(HistoryGroup.week)
                Text("Months").tag(HistoryGroup.month)
                Text("Years").tag(HistoryGroup.year)
            }
        } label: {
            chip(systemImage: "list.bullet") {
                switch model.group {
                case .week: Text("By week")
                case .month: Text("By month")
                case .year: Text("By year")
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

    @ViewBuilder private var totalSection: some View {
        if let total = model.total {
            let currency = ledger.space.currency
            Section {
                LabeledContent("Spent") { MoneyText(amount: total.spent, currency: currency) }
                    .fontWeight(.semibold)
                    .frame(minHeight: 44)
                LabeledContent("Topped up") { MoneyText(amount: total.topUps, currency: currency) }
                    .frame(minHeight: 44)
                LabeledContent("Expenses") { Text("\(total.expenseCount)").monospacedDigit() }
                    .frame(minHeight: 44)
                ForEach(model.resets, id: \.date) { reset in
                    VStack(alignment: .leading, spacing: Space.xs) {
                        Label("Balance restarted on \(ledger.calendar.label(for: reset.date, locale: locale))", systemImage: "arrow.counterclockwise")
                        if reset.over > 0 {
                            StatusLabel(kind: .over, amount: reset.over, currency: currency).font(.footnote)
                        } else {
                            StatusLabel(kind: .within, amount: reset.left, currency: currency).font(.footnote)
                        }
                        if let note = reset.note {
                            Text(verbatim: note).font(.footnote).foregroundStyle(Token.textSecondary)
                        }
                    }
                    .frame(minHeight: 44)
                    .accessibilityElement(children: .combine)
                }
            } header: {
                Text("Total for these dates")
            }
        }
    }

    @ViewBuilder private var rowsSection: some View {
        Section {
            if let error = model.error {
                if case .api(let auth) = error { ErrorBanner(error: auth) } else { StatusBanner(kind: .error, message: error.message) }
                Button("Try again") { Task { await model.load() } }
                    .frame(minHeight: 44)
            }
            if !model.hasLoaded, model.error == nil {
                ProgressView().accessibilityLabel("Loading")
            } else if model.hasLoaded, model.rows.isEmpty {
                Text("Nothing to show for these dates. Try a different range.")
                    .foregroundStyle(Token.textSecondary)
            }
            ForEach(model.rows) { row in
                if row.isMonth {
                    NavigationLink {
                        MonthDetailView(ledger: ledger, row: row)
                    } label: { HistoryRowView(row: row, currency: ledger.space.currency, calendar: ledger.calendar) }
                } else {
                    HistoryRowView(row: row, currency: ledger.space.currency, calendar: ledger.calendar)
                }
            }
            if model.canLoadMore {
                Button("Show more") { Task { await model.loadMore() } }
                    .frame(minHeight: 44)
            }
        } footer: {
            Text("Weeks run Monday to Sunday. A week that spans two months is split by date when you group by month.")
        }
    }
}

private struct HistoryRowView: View {
    let row: HistoryRow
    let currency: Currency
    let calendar: LedgerCalendar
    @Environment(\.locale) private var locale

    var body: some View {
        VStack(alignment: .leading, spacing: Space.xs) {
            TrailingValueRow {
                title.font(.headline)
            } trailing: {
                MoneyText(amount: row.spent, currency: currency).font(.headline)
            }
            Text("Top-ups \(MoneyFormatter.string(row.topUps, currency: currency, locale: locale))")
                .monospacedDigit()
                .font(.footnote)
                .foregroundStyle(Token.textSecondary)
            Text("\(row.expenseCount) expenses")
                .font(.footnote)
                .foregroundStyle(Token.textSecondary)
        }
        .frame(minHeight: 44)
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder private var title: some View {
        switch row.group {
        case HistoryGroup.month.rawValue:
            Text(calendar.monthLabel(for: row.key, locale: locale))
        case HistoryGroup.year.rawValue:
            Text(verbatim: row.key)
        default:
            Text("\(calendar.label(for: row.startDate, locale: locale)) to \(calendar.label(for: row.endDate, locale: locale))")
        }
    }
}
