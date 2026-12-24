import Foundation

/// The scripted first week of a new hive. The intro is day 1. After it, each new day the
/// player opens the hive brings one new thing: the dance, the colony's jobs, a scout by
/// name, the first wasp warning, the weekly goal, and the bloom season. Until its day,
/// a feature stays out of sight.
///
/// A day opens on the first game day after the lesson before it was shown, so a player
/// who stays away for a day misses nothing: the week just takes longer.
///
/// Everything here is saved under one optional field of `GameState`. Nil means the hive
/// never had a first week (it is older than this, or was made for a test), and then
/// everything is unlocked.

/// The things the first week holds back until their day.
enum FirstWeekFeature: String, Codable, CaseIterable {
    /// The meadow, and scouts dancing after a trip.
    case dance
    /// The Colony screen and the field guide.
    case colony
    /// Scouts as characters.
    case scouts
    /// Wasp sightings and raids.
    case raids
    case weeklyGoal
    /// The bloom season's track.
    case season
}

/// The days of the first week, in order. The number is what gets saved, so keep the numbers.
enum FirstWeekDay: Int, Codable, CaseIterable {
    case building = 1, dance, receivers, scout, raidWarning, weeklyGoal, season

    /// What this day lets the player see for the first time.
    var unlocks: FirstWeekFeature? {
        switch self {
        case .building: return nil
        case .dance: return .dance
        case .receivers: return .colony
        case .scout: return .scouts
        case .raidWarning: return .raids
        case .weeklyGoal: return .weeklyGoal
        case .season: return .season
        }
    }

    static func unlocking(_ feature: FirstWeekFeature) -> FirstWeekDay {
        allCases.first { $0.unlocks == feature } ?? .building
    }
}

struct FirstWeekState: Codable, Equatable {
    /// The game day each day of the week opened on. The first is the day the intro ended.
    var opened: [String]
    /// The days whose lesson the player has been shown.
    var seen: [Int] = [FirstWeekDay.building.rawValue]
    /// The days whose errand (a scripted trip) has been sent.
    var errands: [Int] = []
    /// Set when the last lesson has been shown and the week's gift is paid.
    var finishedAt: Date?

    init(firstDay: String) { opened = [firstDay] }

    var isFinished: Bool { finishedAt != nil }
    /// The newest day that has opened.
    var day: FirstWeekDay { FirstWeekDay(rawValue: opened.count) ?? .season }
    func hasOpened(_ day: FirstWeekDay) -> Bool { opened.count >= day.rawValue }
    func hasSeen(_ day: FirstWeekDay) -> Bool { seen.contains(day.rawValue) }
}

/// The numbers the first week runs on.
enum FirstWeekBalance {
    /// Nectar brought home by the errand Hunee sends on the dance day and the scout day.
    static let errandNectar: Double = 20
    static let errandSeconds: TimeInterval = 6
    /// The first wasps land this many game days after they are sighted, at the usual hour.
    static let raidDaysAhead = 2
    /// Royal jelly for finishing the week.
    static let finishJelly = 1

    /// The first goal is small, because the week it is picked in may be nearly over.
    static func goalTarget(_ kind: WeeklyGoalKind, _ size: GoalSize) -> Int {
        switch (kind, size) {
        case (.tasks, .small): return 3
        case (.tasks, .medium): return 5
        case (.tasks, .large): return 8
        case (_, .small): return 1
        case (_, .medium): return 2
        case (_, .large): return 3
        }
    }

    static func goalJelly(_ size: GoalSize) -> Int { size == .large ? 2 : 1 }

    /// A little honey on top, so each size pays more than the one before it.
    static func goalHoney(_ size: GoalSize) -> Double {
        switch size {
        case .small: return 0
        case .medium: return 30
        case .large: return 60
        }
    }
}

extension GameState {
    // MARK: Reading

    /// True while the hive is in its first week.
    var firstWeekActive: Bool { firstWeek.map { !$0.isFinished } ?? false }

    /// Whether the player may see `feature` yet. Always true outside the first week.
    func unlocked(_ feature: FirstWeekFeature) -> Bool {
        guard let week = firstWeek, !week.isFinished else { return true }
        return week.hasOpened(FirstWeekDay.unlocking(feature))
    }

    /// The day whose lesson is waiting to be shown, if any.
    var firstWeekLesson: FirstWeekDay? {
        guard let week = firstWeek, !week.isFinished, !week.hasSeen(week.day) else { return nil }
        return week.day
    }

    /// The day that opens next time, while today's lesson has been shown. For the teaser.
    var firstWeekNext: FirstWeekDay? {
        guard let week = firstWeek, !week.isFinished, week.hasSeen(week.day) else { return nil }
        return FirstWeekDay(rawValue: week.day.rawValue + 1)
    }

    /// The scout the first week introduces: the hive's first.
    var firstWeekScout: ScoutProfile { scouts.first ?? ScoutProfile.all[0] }

    // MARK: Moving through the week

    /// Starts the first week. Called once, when the intro ends.
    mutating func beginFirstWeek(now: Date, calendar: Calendar = .current) {
        guard firstWeek == nil else { return }
        firstWeek = FirstWeekState(firstDay: GameState.day(of: now, calendar: calendar))
    }

    /// Opens the next day once a new game day has begun and the lesson before it was
    /// shown. Called at the end of `advance(to:)`.
    mutating func settleFirstWeek(now: Date, calendar: Calendar = .current) {
        guard var week = firstWeek, !week.isFinished, introDone else { return }
        let today = GameState.day(of: now, calendar: calendar)
        guard week.hasSeen(week.day), week.opened.count < FirstWeekDay.allCases.count,
              let last = week.opened.last, today > last else { return }
        week.opened.append(today)
        firstWeek = week
        if week.day == .raidWarning { sightFirstRaid(now: now, calendar: calendar) }
    }

    /// The first wasps are sighted the moment their day opens, whatever the weekday,
    /// and land two days later in the afternoon.
    private mutating func sightFirstRaid(now: Date, calendar: Calendar) {
        let start = GameState.day(of: GameState.weekStart(of: now, calendar: calendar), calendar: calendar)
        var current = week ?? WeekState(start: start)
        guard current.raid == nil else { return }
        // Noon of the game day is always inside it, so adding whole days lands on the right date.
        let noon = GameState.dayEnd(of: now, calendar: calendar).addingTimeInterval(-16 * 3600)
        let landingDay = calendar.date(byAdding: .day, value: FirstWeekBalance.raidDaysAhead, to: noon) ?? noon
        let lands = calendar.date(bySettingHour: RaidBalance.landsHour, minute: 0, second: 0, of: landingDay) ?? landingDay
        current.raid = WaspRaid(sightedAt: now, landsAt: lands, wasps: RaidBalance.wasps(chamberLevel: level(.queensChamber)))
        current.raidSettled = false
        week = current
    }

    /// The player has been shown `day`'s lesson. The last one ends the week and pays its gift.
    mutating func markFirstWeekSeen(_ day: FirstWeekDay, now: Date) {
        guard var week = firstWeek, week.hasOpened(day), !week.hasSeen(day) else { return }
        week.seen.append(day.rawValue)
        if day == .receivers { discover(BeeRole.receiver.guideID, now: now) }
        if day == .season {
            week.finishedAt = now
            royalJelly += FirstWeekBalance.finishJelly
        }
        firstWeek = week
        // The season opens with its first step already in reach (Seasons.swift).
        if day == .season { grantSeasonPetals(season?.current?.stepCost ?? 10, now: now) }
    }

    /// On the dance day and the scout day Hunee sends the scout on a short errand, so there
    /// is a dance to read right away. On the scout day she comes back from a patch nobody knew.
    /// Returns nil when that day has had its errand, or isn't open.
    @discardableResult
    mutating func sendFirstWeekErrand(_ day: FirstWeekDay, now: Date) -> ForagerTrip? {
        guard day == .dance || day == .scout, var week = firstWeek, week.hasOpened(day),
              !week.errands.contains(day.rawValue), unlocked(.dance) else { return nil }
        let scout = firstWeekScout.name
        // Roll 0 always leads to the nearest patch nobody has found.
        let patch = day == .scout ? pickPatch(for: scout, roll: 0) : pickPatch(for: scout, roll: 99)
        let trip = ForagerTrip(scout: scout, nectar: FirstWeekBalance.errandNectar, leftAt: now,
                               returnsAt: now.addingTimeInterval(FirstWeekBalance.errandSeconds),
                               taskTitle: "Hunee's errand", patchID: patch)
        trips.append(trip)
        week.errands.append(day.rawValue)
        firstWeek = week
        return trip
    }

    // MARK: Alerts

    /// While another day of the first week is waiting, the morning alert says so.
    func firstWeekMorning(wake: Date, calendar: Calendar = .current) -> (title: String, body: String)? {
        guard let next = firstWeekNext, let last = firstWeek?.opened.last,
              GameState.day(of: wake, calendar: calendar) > last else { return nil }
        return ("Hunee has something new", "Day \(next.rawValue) of your first week is ready in the hive.")
    }

    #if DEBUG
    /// For testing on a phone: starts the first week over, or opens its next day at once.
    mutating func debugFirstWeek(now: Date, calendar: Calendar = .current) {
        guard var week = firstWeek, !week.isFinished else {
            firstWeek = FirstWeekState(firstDay: GameState.day(of: now, calendar: calendar))
            return
        }
        guard week.opened.count < FirstWeekDay.allCases.count else { return }
        if !week.hasSeen(week.day) { week.seen.append(week.day.rawValue) }
        week.opened.append(GameState.day(of: now, calendar: calendar))
        firstWeek = week
        if week.day == .raidWarning { sightFirstRaid(now: now, calendar: calendar) }
    }
    #endif
}
