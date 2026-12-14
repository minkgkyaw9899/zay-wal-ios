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
}
