import Foundation

/// Turns the game's day strings ("2026-12-23") into dates and back.
enum JournalDates {
    /// Noon on that day, which is safely inside the game day of the same name.
    static func date(_ day: String) -> Date? {
        let parts = day.split(separator: "-").compactMap { Int($0) }
        guard parts.count == 3 else { return nil }
        return Calendar.current.date(from: DateComponents(year: parts[0], month: parts[1], day: parts[2], hour: 12))
    }

    static func title(_ day: String) -> String {
        guard let noon = JournalDates.date(day) else { return day }
        return noon.formatted(.dateTime.weekday(.wide).month(.wide).day())
    }

    static func time(_ date: Date) -> String { date.formatted(date: .omitted, time: .shortened) }

    // MARK: Months ("2026-12")

    /// "December 2026".
    static func monthTitle(_ month: String) -> String {
        JournalDates.date(month + "-01")?.formatted(.dateTime.month(.wide).year()) ?? month
    }

    /// "Dec 2026".
    static func shortMonthTitle(_ month: String) -> String {
        JournalDates.date(month + "-01")?.formatted(.dateTime.month(.abbreviated).year()) ?? month
    }

    /// "December".
    static func monthName(_ month: String) -> String {
        JournalDates.date(month + "-01")?.formatted(.dateTime.month(.wide)) ?? month
    }

    /// Every month from `first` to `last`, both included, or just `last` if `first` is later.
    static func months(from first: String, to last: String) -> [String] {
        guard let start = monthNumber(first), let end = monthNumber(last), start < end else { return [last] }
        return (start...end).map { String(format: "%04d-%02d", $0 / 12, $0 % 12 + 1) }
    }

    /// How many months `later` comes after `earlier` (never less than 0).
    static func monthsBetween(_ earlier: String, _ later: String) -> Int {
        guard let start = monthNumber(earlier), let end = monthNumber(later) else { return 0 }
        return max(0, end - start)
    }

    /// Months counted from year 0, so they can be stepped through.
    private static func monthNumber(_ month: String) -> Int? {
        let parts = month.split(separator: "-").compactMap { Int($0) }
        guard parts.count == 2 else { return nil }
        return parts[0] * 12 + parts[1] - 1
    }
}

/// One month of the Journal Comb.
struct JournalMonth: Equatable {
    /// "2026-12".
    let key: String
    /// Day strings, first to last.
    let days: [String]
    let title: String

    /// The month `monthsBack` months before the one `day` is in.
    init(of day: String, monthsBack: Int = 0) {
        let calendar = Calendar.current
        let date = JournalDates.date(String(day.prefix(7)) + "-01") ?? Date()
        let first = calendar.date(byAdding: .month, value: -monthsBack, to: date) ?? date
        let count = calendar.range(of: .day, in: .month, for: first)?.count ?? 30
        days = (0..<count).compactMap { offset in
            calendar.date(byAdding: .day, value: offset, to: first).map { GameState.day(of: $0) }
        }
        key = String(GameState.day(of: first).prefix(7))
        title = first.formatted(.dateTime.month(.wide).year())
    }
}
