import Foundation

/// The hive's week: Monday to Sunday, in game days (which start at 4 am).
/// It carries the weekly goal and the wasp raid. Everything here is saved under
/// one optional field of `GameState`, so hives from before weeks existed still load.
struct WeekState: Codable, Equatable {
    /// The Monday this week began, as a game day ("2027-01-04").
    var start: String
    /// This week's raid, from the moment the wasps are sighted until it has landed.
    var raid: WaspRaid?
    /// True once this week's raid is over (or was never going to happen), so no second one is made.
    var raidSettled = false
    /// The last raid that landed, kept until the next one so the hive can show how it went.
    var lastRaid: RaidOutcome?
    /// The goal picked this week.
    var goal: WeeklyGoal?
    /// Game days this week on which vigor was Steady or better.
    var steadyDays: [String] = []
    /// Totals since the hive began.
    var goalsMet = 0
    var raidsDrivenOff = 0

    init(start: String) { self.start = start }
}

extension GameState {
    /// The moment the week of `date` began: Monday, 4 am.
    static func weekStart(of date: Date, calendar: Calendar = .current) -> Date {
        let shifted = date.addingTimeInterval(-Double(Balance.dayStartHour) * 3600)
        let day = calendar.startOfDay(for: shifted)
        // Weekday 1 is Sunday, 2 is Monday.
        let sinceMonday = (calendar.component(.weekday, from: day) + 5) % 7
        let monday = calendar.date(byAdding: .day, value: -sinceMonday, to: day) ?? day
        return monday.addingTimeInterval(Double(Balance.dayStartHour) * 3600)
    }

    /// The moment the week of `date` ends (the next Monday, 4 am).
    static func weekEnd(of date: Date, calendar: Calendar = .current) -> Date {
        let start = weekStart(of: date, calendar: calendar)
        let monday = calendar.startOfDay(for: start)
        let next = calendar.date(byAdding: .day, value: 7, to: monday) ?? monday.addingTimeInterval(7 * 86400)
        return next.addingTimeInterval(Double(Balance.dayStartHour) * 3600)
    }

    /// A clock time on one of the week's days (0 is Monday).
    static func weekMoment(day: Int, hour: Int, inWeekOf date: Date, calendar: Calendar = .current) -> Date {
        let monday = calendar.startOfDay(for: weekStart(of: date, calendar: calendar))
        let that = calendar.date(byAdding: .day, value: day, to: monday) ?? monday.addingTimeInterval(Double(day) * 86400)
        return calendar.date(bySettingHour: hour, minute: 0, second: 0, of: that) ?? that.addingTimeInterval(Double(hour) * 3600)
    }

    /// The game days of the week of `date`, Monday first.
    static func weekDays(of date: Date, calendar: Calendar = .current) -> [String] {
        let start = weekStart(of: date, calendar: calendar)
        return (0..<7).map { i in
            GameState.day(of: weekMoment(day: i, hour: 12, inWeekOf: start, calendar: calendar), calendar: calendar)
        }
    }

    /// Whole days left in the week after today.
    static func daysLeftInWeek(after date: Date, calendar: Calendar = .current) -> Int {
        let today = GameState.day(of: date, calendar: calendar)
        let days = weekDays(of: date, calendar: calendar)
        guard let i = days.firstIndex(of: today) else { return 0 }
        return days.count - 1 - i
    }

    /// Keeps the week up to date: starts a new one on Monday, notes Steady days, pays a
    /// met goal, and sights and lands the wasps. Called at the end of `advance(to:)`.
    mutating func settleWeek(now: Date, calendar: Calendar = .current) {
        // The week belongs to free play. The intro has its own raid.
        guard introDone else { return }
        let start = GameState.day(of: GameState.weekStart(of: now, calendar: calendar), calendar: calendar)
        var current = week ?? WeekState(start: start)

        if current.start != start {
            // A raid still waiting from the week before lands first (or is forgotten if it is old).
            week = current
            landRaidIfDue(now: now, calendar: calendar)
            current = week ?? current
            var fresh = WeekState(start: start)
            fresh.lastRaid = current.lastRaid
            fresh.goalsMet = current.goalsMet
            fresh.raidsDrivenOff = current.raidsDrivenOff
            // Wasps sighted late in the week (the first week's) are still on their way.
            fresh.raid = current.raid
            current = fresh
        }
        week = current

        noteSteadyDay(now: now, calendar: calendar)
        payGoalIfMet(now: now, calendar: calendar)
        sightRaidIfDue(now: now, calendar: calendar)
        landRaidIfDue(now: now, calendar: calendar)
    }

    private mutating func noteSteadyDay(now: Date, calendar: Calendar) {
        guard var current = week, let vigor, vigor.level >= .steady else { return }
        let days = GameState.weekDays(of: now, calendar: calendar)
        guard days.contains(vigor.day), !current.steadyDays.contains(vigor.day) else { return }
        current.steadyDays.append(vigor.day)
        week = current
    }
}
