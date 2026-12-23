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
