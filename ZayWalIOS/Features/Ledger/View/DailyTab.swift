import SwiftUI

/// Daily spend: every day of the week with its total, a filter, a date picker and a quick add per day.
struct DailyTab: View {
    let ledger: LedgerViewModel
    let snapshot: CycleSnapshot
    let onOpenDay: (String) -> Void
    let onQuickAdd: (String) -> Void

    @State private var model: DailyViewModel
    @State private var isChoosingRange = false
    @Environment(\.locale) private var locale

    private struct ReloadKey: Hashable {
        let filter: DayFilter
        let snapshot: CycleSnapshot
        let refresh: Int
    }

    init(ledger: LedgerViewModel, snapshot: CycleSnapshot, onOpenDay: @escaping (String) -> Void, onQuickAdd: @escaping (String) -> Void) {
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
        .task(id: ReloadKey(filter: model.filter, snapshot: snapshot, refresh: ledger.refreshCount)) { await model.load(in: snapshot.cycle) }
        .sheet(isPresented: $isChoosingRange) {
            RangeFilterSheet(ledger: ledger, cycle: snapshot.cycle, filter: model.filter) { model.filter.period = $0 }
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
                Text("This week").tag(DayFilter.Period.cycle)
                Text("Last 7 days").tag(DayFilter.Period.last7Days)
            }
            Button("Choose dates", systemImage: "calendar") { isChoosingRange = true }
        } label: {
            chip(systemImage: "calendar") {
                switch model.filter.period {
                case .cycle: Text("This week")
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
                Text("A filter only changes what you see here. The week status above stays the same.")
            } else if ledger.canEdit {
                Text("Forgot a day? Tap + on that day, or pick it above, and add what was bought.")
            }
        }
    }

    @ViewBuilder private var daysSection: some View {
        Section {
            if let error = model.error {
                if case .api(let auth) = error { ErrorBanner(error: auth) } else { StatusBanner(kind: .error, message: error.message) }
                Button("Try again") { Task { await model.load(in: snapshot.cycle) } }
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
                    if ledger.canEdit {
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

    private var pickerRange: ClosedRange<Date> {
        let start = ledger.calendar.date(from: snapshot.cycle.startDate) ?? .now
        let end = ledger.calendar.date(from: snapshot.cycle.endDate) ?? .now
        return min(start, end)...max(start, end)
    }

    private var pickerDay: Date {
        let today = ledger.calendar.date(from: ledger.calendar.today()) ?? .now
        return min(max(today, pickerRange.lowerBound), pickerRange.upperBound)
    }
}

/// Pick the first and last day to show, inside the open week.
private struct RangeFilterSheet: View {
    let ledger: LedgerViewModel
    let cycle: CycleSnapshot.Info
    let onApply: (DayFilter.Period) -> Void

    @State private var from: Date
    @State private var to: Date
    @Environment(\.dismiss) private var dismiss

    init(ledger: LedgerViewModel, cycle: CycleSnapshot.Info, filter: DayFilter, onApply: @escaping (DayFilter.Period) -> Void) {
        self.ledger = ledger
        self.cycle = cycle
        self.onApply = onApply
        let calendar = ledger.calendar
        let start = calendar.date(from: cycle.startDate) ?? .now
        let today = calendar.date(from: calendar.today()) ?? .now
        let end = calendar.date(from: cycle.endDate) ?? .now
        if case .range(let first, let last) = filter.period {
            _from = State(initialValue: calendar.date(from: first) ?? start)
            _to = State(initialValue: calendar.date(from: last) ?? end)
        } else {
            _from = State(initialValue: start)
            _to = State(initialValue: min(max(today, start), end))
        }
    }

    private var bounds: ClosedRange<Date> {
        let start = ledger.calendar.date(from: cycle.startDate) ?? .now
        let end = ledger.calendar.date(from: cycle.endDate) ?? .now
        return min(start, end)...max(start, end)
    }

    var body: some View {
        NavigationStack {
            Form {
                DatePicker("From", selection: $from, in: bounds, displayedComponents: .date)
                    .frame(minHeight: 44)
                DatePicker("To", selection: $to, in: bounds, displayedComponents: .date)
                    .frame(minHeight: 44)
            }
            .environment(\.timeZone, ledger.calendar.timeZone)
            .navigationTitle("Choose dates")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Apply") {
                        let first = ledger.calendar.day(from: min(from, to))
                        let last = ledger.calendar.day(from: max(from, to))
                        onApply(.range(from: first, to: last))
                        dismiss()
                    }
                }
            }
        }
        .presentationDetents([.medium])
    }
}
