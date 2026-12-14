import Foundation

/// Days are evaluated in the Space timezone, never the device zone (BUSINESS_LOGIC 7.1, 13).
/// A day travels as "YYYY-MM-DD".
nonisolated struct LedgerCalendar: Sendable {
    let timeZone: TimeZone
    private let calendar: Calendar

    /// Falls back to Yangon like the server when the identifier is unknown.
    init(timeZoneIdentifier: String) {
        let zone = TimeZone(identifier: timeZoneIdentifier) ?? TimeZone(identifier: "Asia/Yangon") ?? .gmt
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = zone
        self.timeZone = zone
        self.calendar = calendar
    }

    /// Today's day in the Space timezone.
    func today(now: Date = .now) -> String { day(from: now) }

    func day(from date: Date) -> String {
        let parts = calendar.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04ld-%02ld-%02ld", parts.year ?? 1970, parts.month ?? 1, parts.day ?? 1)
    }

    /// Noon of that day in the Space timezone, so it never slips across midnight.
    func date(from day: String) -> Date? {
        let pieces = day.split(separator: "-").compactMap { Int($0) }
        guard pieces.count == 3 else { return nil }
        return calendar.date(from: DateComponents(
            timeZone: timeZone, year: pieces[0], month: pieces[1], day: pieces[2], hour: 12))
    }

    /// "Fri, 12 Dec" in the user's language, in the Space timezone.
    func label(for day: String, locale: Locale) -> String {
        guard let date = date(from: day) else { return day }
        var style = Date.FormatStyle(timeZone: timeZone).weekday(.abbreviated).day().month(.abbreviated)
        style.locale = locale
        return date.formatted(style)
    }

    /// "12 Dec 2026, 14:30" for an instant, in the user's language and the Space timezone.
    func timeLabel(for date: Date, locale: Locale) -> String {
        var style = Date.FormatStyle(timeZone: timeZone).day().month(.abbreviated).year().hour().minute()
        style.locale = locale
        return date.formatted(style)
    }

    /// "December 2026" for a key like "2026-12", in the user's language and the Space timezone.
    func monthLabel(for key: String, locale: Locale) -> String {
        guard let date = date(from: key + "-01") else { return key }
        var style = Date.FormatStyle(timeZone: timeZone).month(.wide).year()
        style.locale = locale
        return date.formatted(style)
    }

    func addingDays(_ days: Int, to day: String) -> String {
        guard let start = date(from: day), let moved = calendar.date(byAdding: .day, value: days, to: start) else { return day }
        return self.day(from: moved)
    }

    /// First day of the month that holds `day`, "2026-12-14" to "2026-12-01".
    func firstOfMonth(_ day: String) -> String { String(day.prefix(7)) + "-01" }

    /// Last day of the month that holds `day`.
    func lastOfMonth(_ day: String) -> String {
        guard let first = date(from: firstOfMonth(day)),
              let next = calendar.date(byAdding: .month, value: 1, to: first),
              let last = calendar.date(byAdding: .day, value: -1, to: next) else { return day }
        return self.day(from: last)
    }

    /// The same position `months` calendar months away, always the first of that month.
    func firstOfMonth(adding months: Int, to day: String) -> String {
        guard let first = date(from: firstOfMonth(day)), let moved = calendar.date(byAdding: .month, value: months, to: first) else { return day }
        return self.day(from: moved)
    }

    /// The Monday of the week that holds `day` (weeks are Monday to Sunday, BUSINESS_LOGIC 6.1).
    func monday(of day: String) -> String {
        guard let date = date(from: day) else { return day }
        let weekday = calendar.component(.weekday, from: date) // 1 = Sunday
        return addingDays(-((weekday + 5) % 7), to: day)
    }
}
