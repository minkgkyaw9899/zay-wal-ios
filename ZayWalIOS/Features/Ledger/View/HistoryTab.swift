import SwiftUI

/// History of the whole Space: cycles (weekly), calendar months and years (BUSINESS_LOGIC 6.7).
struct HistoryTab: View {
    let ledger: LedgerViewModel
    let snapshot: CycleSnapshot

    @State private var model: HistoryViewModel
    @Environment(\.dynamicTypeSize) private var typeSize

    private struct ReloadKey: Hashable {
        let period: HistoryPeriod
        let snapshot: CycleSnapshot
        let refresh: Int
    }

    init(ledger: LedgerViewModel, snapshot: CycleSnapshot) {
        self.ledger = ledger
        self.snapshot = snapshot
        _model = State(initialValue: ledger.makeHistory())
    }

    var body: some View {
        Group {
            Section { periodPicker.listRowInsets(EdgeInsets(top: Space.s, leading: Space.l, bottom: Space.s, trailing: Space.l)) }
            Section {
                if let error = model.error {
                    if case .api(let auth) = error { ErrorBanner(error: auth) } else { StatusBanner(kind: .error, message: error.message) }
                    Button("Try again") { Task { await model.load() } }
                        .frame(minHeight: 44)
                }
                if !model.hasLoadedCurrent, model.error == nil {
                    ProgressView().accessibilityLabel("Loading")
                } else if model.current.isEmpty, model.error == nil {
                    Text("Nothing to show yet. Once expenses are recorded they appear here.")
                        .foregroundStyle(Token.textSecondary)
                }
                ForEach(model.current) { row in
                    if row.isCycle {
                        NavigationLink {
                            CycleDetailView(ledger: ledger, cycleID: row.key)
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
                Text("Months and years add up expenses by their date, so a week that spans two months is split across them. Weeks are your billing cycles.")
            }
        }
        .task(id: ReloadKey(period: model.period, snapshot: snapshot, refresh: ledger.refreshCount)) { await model.load() }
    }

    @ViewBuilder private var periodPicker: some View {
        if typeSize.isAccessibilitySize {
            Picker("Show", selection: $model.period) { options }
                .pickerStyle(.menu)
        } else {
            Picker("Show", selection: $model.period) { options }
                .pickerStyle(.segmented)
        }
    }

    @ViewBuilder private var options: some View {
        Text("Weeks").tag(HistoryPeriod.cycle)
        Text("Months").tag(HistoryPeriod.month)
        Text("Years").tag(HistoryPeriod.year)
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
            if row.isCycle {
                TrailingValueRow {
                    if (row.over ?? 0) > 0 {
                        StatusLabel(kind: .over, amount: row.over ?? 0, currency: currency)
                    } else {
                        StatusLabel(kind: .within, amount: row.left ?? 0, currency: currency)
                    }
                } trailing: {
                    if row.isOpen { Text("This week").foregroundStyle(Token.textSecondary) }
                }
                .font(.footnote)
            }
        }
        .frame(minHeight: 44)
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder private var title: some View {
        switch row.period {
        case HistoryPeriod.month.rawValue:
            Text(calendar.monthLabel(for: row.key, locale: locale))
        case HistoryPeriod.year.rawValue:
            Text(verbatim: row.key)
        default:
            Text("\(calendar.label(for: row.startDate, locale: locale)) to \(calendar.label(for: row.endDate, locale: locale))")
        }
    }
}
