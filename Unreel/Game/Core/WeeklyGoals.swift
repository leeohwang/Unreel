import Foundation

/// What a weekly goal counts. One kind is offered each week, in turn.
enum WeeklyGoalKind: String, Codable, CaseIterable {
    /// Tasks ticked off (of any kind).
    case tasks
    /// Days that began at Steady vigor or better.
    case steadyDays
    /// Evenings with a sealed journal entry.
    case journal

    var title: String {
        switch self {
        case .tasks: return "Finish tasks"
        case .steadyDays: return "Wake up Steady or better"
        case .journal: return "Write the evening journal"
        }
    }

    /// "12 tasks", "5 mornings", "3 evenings".
    func amount(_ n: Int) -> String {
        switch self {
        case .tasks: return n == 1 ? "1 task" : "\(n) tasks"
        case .steadyDays: return n == 1 ? "1 morning" : "\(n) mornings"
        case .journal: return n == 1 ? "1 evening" : "\(n) evenings"
        }
    }
}

/// The player picks how big the week's goal is.
enum GoalSize: String, Codable, CaseIterable {
    case small, medium, large

    var name: String {
        switch self {
        case .small: return "Light"
        case .medium: return "Steady"
        case .large: return "Ambitious"
        }
    }
}

struct WeeklyGoal: Codable, Equatable {
    var kind: WeeklyGoalKind
    var size: GoalSize
    var target: Int
    /// Royal jelly paid when the target is reached.
    var jelly: Int
    /// Honey paid with it (nil for none, and in goals saved before honey was paid).
    var honey: Double?
    var pickedAt: Date
    /// Set when the goal was reached and paid.
    var metAt: Date?
    /// False until the hive has shown that the goal was met.
    var metSeen = false

    var isMet: Bool { metAt != nil }
}

/// One of the three sizes on offer.
struct GoalOffer: Equatable, Identifiable {
    var kind: WeeklyGoalKind
    var size: GoalSize
    var target: Int
    var jelly: Int
    /// Honey paid on top, 0 for none.
    var honey: Double
    /// False when there are not enough days left in the week to reach it.
    var reachable: Bool

    var id: String { size.rawValue }
}

/// The numbers weekly goals run on. Starting guesses, to be tuned after play testing.
enum GoalBalance {
    static func target(_ kind: WeeklyGoalKind, _ size: GoalSize) -> Int {
        switch (kind, size) {
        case (.tasks, .small): return 10
        case (.tasks, .medium): return 20
        case (.tasks, .large): return 30
        case (.steadyDays, .small), (.journal, .small): return 3
        case (.steadyDays, .medium), (.journal, .medium): return 5
        case (.steadyDays, .large), (.journal, .large): return 7
        }
    }

    static func jelly(_ size: GoalSize) -> Int {
        switch size {
        case .small: return 1
        case .medium: return 2
        case .large: return 3
        }
    }
}

extension GameState {
    /// The kind of goal on offer in the week of `date`. It changes every week, in a fixed order.
    static func goalKind(inWeekOf date: Date, calendar: Calendar = .current) -> WeeklyGoalKind {
        let start = weekStart(of: date, calendar: calendar)
        // Weeks since a fixed Monday (January 4, 2021), so every hive sees the same order.
        let reference = calendar.date(from: DateComponents(year: 2021, month: 1, day: 4, hour: 12)) ?? .distantPast
        let days = calendar.dateComponents([.day], from: reference, to: start.addingTimeInterval(8 * 3600)).day ?? 0
        let index = ((days / 7) % WeeklyGoalKind.allCases.count + WeeklyGoalKind.allCases.count) % WeeklyGoalKind.allCases.count
        return WeeklyGoalKind.allCases[index]
    }

    /// How far this week's count of `kind` has come.
    func weekProgress(_ kind: WeeklyGoalKind, now: Date, calendar: Calendar = .current) -> Int {
        let days = Set(GameState.weekDays(of: now, calendar: calendar))
        switch kind {
        case .tasks:
            return tasks.filter { $0.isDone && days.contains($0.day) }.count
        case .steadyDays:
            var steady = Set((week?.steadyDays ?? []).filter { days.contains($0) })
            if let vigor, vigor.level >= .steady, days.contains(vigor.day) { steady.insert(vigor.day) }
            return steady.count
        case .journal:
            return journal.filter { days.contains($0.day) }.count
        }
    }

    /// The most `kind` could still reach this week.
    private func weekCeiling(_ kind: WeeklyGoalKind, now: Date, calendar: Calendar) -> Int {
        let have = weekProgress(kind, now: now, calendar: calendar)
        let left = GameState.daysLeftInWeek(after: now, calendar: calendar)
        let today = GameState.day(of: now, calendar: calendar)
        switch kind {
        case .tasks:
            return Int.max
        case .steadyDays:
            // Today can still count while its vigor isn't set.
            return have + left + (vigor?.day == today ? 0 : 1)
        case .journal:
            return have + left + (journalEntry(on: today) == nil ? 1 : 0)
        }
    }

    /// The three sizes the player can pick from this week. Empty once a goal is picked.
    func goalOffers(now: Date, calendar: Calendar = .current) -> [GoalOffer] {
        guard introDone, week?.goal == nil, unlocked(.weeklyGoal) else { return [] }
        let kind = GameState.goalKind(inWeekOf: now, calendar: calendar)
        let ceiling = weekCeiling(kind, now: now, calendar: calendar)
        return GoalSize.allCases.map { size in
            // A hive's first goal is a small one (FirstWeek.swift).
            let target = firstWeekActive ? FirstWeekBalance.goalTarget(kind, size) : GoalBalance.target(kind, size)
            let jelly = firstWeekActive ? FirstWeekBalance.goalJelly(size) : GoalBalance.jelly(size)
            let honey = firstWeekActive ? FirstWeekBalance.goalHoney(size) : 0
            return GoalOffer(kind: kind, size: size, target: target, jelly: jelly, honey: honey, reachable: target <= ceiling)
        }
    }

    /// Picks this week's goal. What was already done this week counts. False if a goal
    /// is already picked or the size can no longer be reached.
    @discardableResult
    mutating func pickGoal(_ size: GoalSize, now: Date, calendar: Calendar = .current) -> Bool {
        settleWeek(now: now, calendar: calendar)
        guard var current = week, current.goal == nil,
              let offer = goalOffers(now: now, calendar: calendar).first(where: { $0.size == size }), offer.reachable
        else { return false }
        current.goal = WeeklyGoal(kind: offer.kind, size: size, target: offer.target, jelly: offer.jelly,
                                  honey: offer.honey > 0 ? offer.honey : nil, pickedAt: now)
        week = current
        payGoalIfMet(now: now, calendar: calendar)
        return true
    }

    /// Progress toward the picked goal, never past its target.
    func goalProgress(now: Date, calendar: Calendar = .current) -> Int {
        guard let goal = week?.goal else { return 0 }
        if goal.isMet { return goal.target }
        return min(goal.target, weekProgress(goal.kind, now: now, calendar: calendar))
    }

    /// Pays the reward the moment the target is reached.
    mutating func payGoalIfMet(now: Date, calendar: Calendar = .current) {
        guard var current = week, var goal = current.goal, !goal.isMet,
              weekProgress(goal.kind, now: now, calendar: calendar) >= goal.target else { return }
        goal.metAt = now
        current.goal = goal
        current.goalsMet += 1
        week = current
        royalJelly += goal.jelly
        // As far as the stores have room.
        let room = max(0, honeyCap - honey)
        honey += min(goal.honey ?? 0, room)
    }

    /// The hive has shown that the goal was met.
    mutating func markGoalSeen() {
        guard var current = week, current.goal?.isMet == true else { return }
        current.goal?.metSeen = true
        week = current
    }
}
