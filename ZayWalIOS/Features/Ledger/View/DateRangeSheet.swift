import SwiftUI

/// Pick the first and last day of a range, in the Space timezone. Shared by Daily spend and History.
struct DateRangeSheet: View {
    let calendar: LedgerCalendar
    /// Oldest day that can be picked. The newest is today.
    let earliest: String
    /// Longest range allowed, in days.
    let maxDays: Int
    let onApply: (_ from: String, _ to: String) -> Void

    @State private var from: Date
    @State private var to: Date
    @Environment(\.dismiss) private var dismiss

    init(
        calendar: LedgerCalendar, earliest: String, maxDays: Int, initial: (from: String, to: String),
        onApply: @escaping (String, String) -> Void
    ) {
        self.calendar = calendar
        self.earliest = earliest
        self.maxDays = maxDays
        self.onApply = onApply
        _from = State(initialValue: calendar.date(from: initial.from) ?? .now)
        _to = State(initialValue: calendar.date(from: initial.to) ?? .now)
    }

    private var bounds: ClosedRange<Date> {
        let start = calendar.date(from: earliest) ?? .now
        let end = calendar.date(from: calendar.today()) ?? .now
        return min(start, end)...max(start, end)
    }

    private var first: String { calendar.day(from: min(from, to)) }
    private var last: String { calendar.day(from: max(from, to)) }
    private var isTooLong: Bool { calendar.addingDays(maxDays - 1, to: first) < last }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    DatePicker("From", selection: $from, in: bounds, displayedComponents: .date)
                        .frame(minHeight: 44)
                    DatePicker("To", selection: $to, in: bounds, displayedComponents: .date)
                        .frame(minHeight: 44)
                } footer: {
                    if isTooLong {
                        Label("Pick up to \(maxDays) days at a time.", systemImage: "exclamationmark.triangle.fill")
                            .foregroundStyle(Token.over)
                    }
                }
            }
            .environment(\.timeZone, calendar.timeZone)
            .navigationTitle("Choose dates")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Apply") {
                        onApply(first, last)
                        dismiss()
                    }
                    .disabled(isTooLong)
                }
            }
        }
        .presentationDetents([.medium, .large])
    }
}
