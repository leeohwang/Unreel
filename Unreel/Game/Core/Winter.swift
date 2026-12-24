import Foundation

// Winter mode. Real colonies stop foraging in winter, pull into a tight cluster around
// the queen and live on their honey. Here it is the pause for travel, illness or a hard
// week: the player turns it on, time stands still for the hive, and nothing is lost.
// The streak is frozen for up to 14 days.
//
// A hive nobody has opened for three days clusters by itself, so a player who comes
// back after a lapse finds the bees waiting, not a ruin. One tap wakes them, with a
// small nectar flow as a welcome.
//
// While the hive is wintering `advance(to:)` does nothing and `clock` stays where it
// was. Waking moves everything that was waiting forward by the time spent frozen.
//
// Everything saved here hangs off `GameState.winter`, which is optional, so hives
// saved before winter mode existed still load.

extension Balance {
    /// How long winter keeps the streak safe.
    static let winterStreakFreeze: TimeInterval = 14 * 86400
    /// A hive left unopened this long clusters by itself.
    static let winterAutoAfter: TimeInterval = 3 * 86400
    /// After waking from a winter the player started, the next one has to wait this long.
    static let winterRest: TimeInterval = 7 * 86400
    /// Waking after at least this long starts a welcome-back nectar flow.
    static let welcomeFlowAfter: TimeInterval = 86400
    /// Extra share of nectar on every trip during the welcome-back flow...
    static let welcomeFlowBonus = 0.5
    /// ...which lasts to the end of the game day, and at least this long.
    static let welcomeFlowMin: TimeInterval = 12 * 3600
    /// Sunday is the week's nectar flow: every trip brings double.
    static let sundayFlowBonus = 1.0
    /// A raid that would have landed during winter lands this long after waking instead.
    static let raidAfterWinter: TimeInterval = 86400
}

/// The hive in its winter cluster.
struct WinterCluster: Codable, Equatable {
    var since: Date
    /// True when the hive clustered by itself after being left alone.
    var auto: Bool
}

/// A stretch when every forager trip brings home extra nectar.
struct NectarFlow: Codable, Equatable {
    var until: Date
    /// 0.5 is half as much again.
    var bonus: Double
}

/// How the last winter ended, for the welcome-back card.
struct WinterWake: Codable, Equatable {
    var at: Date
    /// Game days spent in the cluster.
    var days: Int
    var auto: Bool
    /// The streak as it was when winter began, and whether it came through.
    var streakWas: Int
    var streakKept: Bool
    var flow: NectarFlow?
    /// False until the hive has shown it.
    var seen = false
}

struct WinterBook: Codable, Equatable {
    var cluster: WinterCluster?
    /// The last moment the player had the game open.
    var lastOpened: Date?
    /// When the player may start winter again.
    var readyAt: Date?
    var flow: NectarFlow?
    var lastWake: WinterWake?
}

extension GameState {
    var isWintering: Bool { winter?.cluster != nil }
    var winterCluster: WinterCluster? { winter?.cluster }

    /// Until when the streak is safe, while wintering with a streak to keep.
    var winterStreakSafeUntil: Date? {
        guard let cluster = winter?.cluster, streak.count > 0 else { return nil }
        return cluster.since.addingTimeInterval(Balance.winterStreakFreeze)
    }

    /// The last wake, while the hive hasn't shown it.
    var winterWakeToShow: WinterWake? {
        guard let wake = winter?.lastWake, !wake.seen else { return nil }
        return wake
    }

    mutating func markWinterWakeSeen() {
        guard winter?.lastWake != nil else { return }
        winter?.lastWake?.seen = true
    }

    /// Notes that the player has the game open. The app calls it after `advance(to:)`.
    mutating func noteOpened(now: Date) {
        guard !isWintering else { return }
        var book = winter ?? WinterBook()
        book.lastOpened = now
        winter = book
    }

    // MARK: Starting

    enum WinterBlock: Equatable {
        case alreadyOn
        /// Winter waits until the intro is over.
        case introRunning
        /// The bees were in a cluster not long ago.
        case resting(until: Date)
    }

    /// Why winter can't be started right now, or nil if it can.
    func winterBlock(now: Date) -> WinterBlock? {
        if isWintering { return .alreadyOn }
        if !introDone { return .introRunning }
        if let ready = winter?.readyAt, now < ready { return .resting(until: ready) }
        return nil
    }

    /// Puts the hive into its winter cluster. Call `advance(to:)` first.
    @discardableResult
    mutating func startWinter(now: Date, calendar: Calendar = .current) -> WinterBlock? {
        if let block = winterBlock(now: now) { return block }
        beginCluster(at: now, auto: false)
        return nil
    }

    /// The moment a hive nobody has opened clusters by itself, if that is at or before `now`.
    func clusterDue(by now: Date) -> Date? {
        guard !isWintering, introDone, let last = winter?.lastOpened else { return nil }
        let at = last.addingTimeInterval(Balance.winterAutoAfter)
        return at <= now ? at : nil
    }

    mutating func beginCluster(at date: Date, auto: Bool) {
        var book = winter ?? WinterBook()
        book.cluster = WinterCluster(since: date, auto: auto)
        book.flow = nil
        winter = book
        clock = max(clock, date)
        // The night is called off: no night shift, and the hive is not waiting for a morning.
        nightShift = nil
        inBedSince = nil
        bedOnTime = false
        discover("behavior-winter-cluster", now: date)
    }

    // MARK: Waking

    /// Wakes the hive. Everything that was waiting moves forward by the time spent in the
    /// cluster, so trips, ages, habits and the streak pick up where they stopped.
    /// Returns nil when the hive wasn't wintering.
    @discardableResult
    mutating func wakeFromWinter(now: Date, calendar: Calendar = .current) -> WinterWake? {
        guard var book = winter, let cluster = book.cluster else { return nil }
        let seconds = max(0, now.timeIntervalSince(cluster.since))
        let days = max(0, GameState.days(from: GameState.day(of: cluster.since, calendar: calendar),
                                         to: GameState.day(of: now, calendar: calendar), calendar: calendar))
        func later(_ day: String) -> String { GameState.day(day, minus: -days, calendar: calendar) }

        for i in trips.indices {
            trips[i].leftAt.addTimeInterval(seconds)
            trips[i].returnsAt.addTimeInterval(seconds)
        }
        thawSwarm(seconds: seconds, days: days, calendar: calendar)
        if var m = meadow {
            for i in m.dances.indices { m.dances[i].expiresAt.addTimeInterval(seconds) }
            meadow = m
        }
        // Winter bees live long: nobody aged in the cluster.
        if let list = beeCohorts { beeCohorts = list.map { BeeCohort(day: later($0.day), count: $0.count) } }
        for i in habits.indices { habits[i].lastDoneDay = habits[i].lastDoneDay.map(later) }

        let streakWas = streak.count
        let kept = seconds <= Balance.winterStreakFreeze
        if streak.count > 0 {
            if kept {
                streak.lastActionDay = streak.lastActionDay.map(later)
            } else {
                streak.count = 0
                streak.lastActionDay = nil
                tally.streakLost = true
            }
        }

        // A raid that would have landed while the hive slept gets a day's notice instead.
        if var current = week, var raid = current.raid, raid.landsAt <= now {
            raid.landsAt = now.addingTimeInterval(Balance.raidAfterWinter)
            current.raid = raid
            week = current
        }

        var flow: NectarFlow?
        if seconds >= Balance.welcomeFlowAfter {
            let until = max(GameState.dayEnd(of: now, calendar: calendar), now.addingTimeInterval(Balance.welcomeFlowMin))
            flow = NectarFlow(until: until, bonus: Balance.welcomeFlowBonus)
        }
        let wake = WinterWake(at: now, days: days, auto: cluster.auto, streakWas: streakWas,
                              streakKept: kept || streakWas == 0, flow: flow)
        book.cluster = nil
        book.flow = flow
        book.lastOpened = now
        if !cluster.auto { book.readyAt = now.addingTimeInterval(Balance.winterRest) }
        book.lastWake = wake
        winter = book
        clock = max(clock, now)
        return wake
    }

    // MARK: Nectar flow

    /// The nectar flow running at `date`: the welcome back after winter, or Sunday's.
    func nectarFlow(at date: Date, calendar: Calendar = .current) -> NectarFlow? {
        guard introDone, !isWintering else { return nil }
        var best: NectarFlow?
        if let flow = winter?.flow, flow.until > date { best = flow }
        let shifted = date.addingTimeInterval(-Double(Balance.dayStartHour) * 3600)
        if calendar.component(.weekday, from: shifted) == 1, (best?.bonus ?? 0) < Balance.sundayFlowBonus {
            best = NectarFlow(until: GameState.dayEnd(of: date, calendar: calendar), bonus: Balance.sundayFlowBonus)
        }
        return best
    }

    /// The extra share of nectar a trip sent at `date` brings home.
    func flowBonus(at date: Date, calendar: Calendar = .current) -> Double {
        nectarFlow(at: date, calendar: calendar)?.bonus ?? 0
    }

    // MARK: Alerts

    /// While wintering the hive is quiet: one reminder the day before the streak's freeze ends.
    func winterAlerts(now: Date, calendar: Calendar = .current) -> [PlannedAlert] {
        guard let cluster = winter?.cluster, let safe = winterStreakSafeUntil else { return [] }
        let fireAt = safe.addingTimeInterval(-86400)
        guard fireAt > now else { return [] }
        return [PlannedAlert(id: "winter-\(GameState.day(of: cluster.since, calendar: calendar))", fireAt: fireAt,
                             title: "Winter ends tomorrow",
                             body: "Your \(streak.count)-day streak is safe until then. One tap wakes the hive.")]
    }

    /// The notice for the moment an unopened hive clusters by itself.
    func clusterAlert(now: Date, calendar: Calendar = .current) -> PlannedAlert? {
        guard !isWintering, introDone, let last = winter?.lastOpened else { return nil }
        let at = last.addingTimeInterval(Balance.winterAutoAfter)
        guard at > now else { return nil }
        return PlannedAlert(id: "cluster-\(GameState.day(of: at, calendar: calendar))", fireAt: at,
                            title: "The bees have clustered",
                            body: "They are keeping warm until you are back. Nothing is lost.")
    }
}
