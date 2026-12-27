import Foundation

// Coming back. After a few hours away the hive says what happened in the meantime, with
// the events that are on. On the first visit of a day the morning report does that job
// instead, with the same events in it, so there is only ever one of the two.

extension Balance {
    /// Being away for less than this is not worth a welcome.
    static let welcomeBackAfter: TimeInterval = 2 * 3600
}

/// What happened between two visits.
struct AwayNews: Equatable {
    /// When the player was last here.
    var since: Date
    var nectar: Double = 0
    var honey: Double = 0
    var pollen: Double = 0
    var beesHatched = 0
    var builds: [Built] = []
    /// Wasps were sighted in the meantime.
    var waspsSighted = false

    struct Built: Equatable {
        var kind: StructureKind
        var level: Int
    }

    /// Nothing a player would call news.
    var isEmpty: Bool {
        nectar < 1 && honey < 1 && pollen < 1 && beesHatched == 0 && builds.isEmpty && !waspsSighted
    }
}

/// Something with an end to it that is on in the hive right now.
struct HiveEvent: Equatable, Identifiable {
    enum Kind: Equatable {
        /// Wasps on their way. Their event ends when they land.
        case wasps(count: Int)
        /// Trips bring this many times the nectar.
        case nectarFlow(times: Double)
        case season(Bloom)
    }

    var kind: Kind
    var endsAt: Date

    var id: String {
        switch kind {
        case .wasps: return "wasps"
        case .nectarFlow: return "flow"
        case .season: return "season"
        }
    }
}

extension GameState {
    /// The news of the time away, if the player was away long enough. `self` is the hive
    /// after `advance(to:)`; `before` is the hive as it was left, and `events` is what
    /// advancing returned. Nil too during the intro and in winter, which has its own welcome.
    func awayNews(since before: GameState, events: [GameEvent], now: Date) -> AwayNews? {
        guard introDone, !isWintering, let last = before.winter?.lastOpened,
              now.timeIntervalSince(last) >= Balance.welcomeBackAfter else { return nil }
        var news = AwayNews(since: last)
        news.honey = max(0, tally.honeyRipened - before.tally.honeyRipened)
        news.pollen = max(0, tally.pollenEarned - before.tally.pollenEarned)
        for event in events {
            switch event {
            case .foragersReturned(_, let nectar): news.nectar += nectar
            case .beesHatched(let count): news.beesHatched += count
            case .buildFinished(let kind, let level): news.builds.append(.init(kind: kind, level: level))
            case .cleared(let pollen): news.pollen += pollen
            // Days turn at 4 am, so the streak is always the morning report's to tell.
            case .milestone, .streakLost, .streakSaved: break
            }
        }
        news.waspsSighted = raidComing.map { $0.sightedAt > last } ?? false
        return news
    }

    /// The events that are on, soonest to end first. The bloom season always runs, so it
    /// only counts on the day it opens and in its last week.
    func hiveEvents(now: Date, calendar: Calendar = .current) -> [HiveEvent] {
        guard introDone, !isWintering else { return [] }
        var events: [HiveEvent] = []
        if let raid = raidComing, unlocked(.raids), raid.landsAt > now {
            events.append(HiveEvent(kind: .wasps(count: raid.wasps), endsAt: raid.landsAt))
        }
        if let flow = nectarFlow(at: now, calendar: calendar) {
            events.append(HiveEvent(kind: .nectarFlow(times: 1 + flow.bonus), endsAt: flow.until))
        }
        let today = GameState.day(of: now, calendar: calendar)
        if let season = seasonProgress(now: now, calendar: calendar), season.id == GameState.seasonID(of: now, calendar: calendar),
           season.daysLeft < 7 || today.hasSuffix("-01") {
            let dayEnd = GameState.dayEnd(of: now, calendar: calendar)
            let end = calendar.date(byAdding: .day, value: season.daysLeft, to: dayEnd) ?? dayEnd
            events.append(HiveEvent(kind: .season(season.bloom), endsAt: end))
        }
        return events.sorted { $0.endsAt < $1.endsAt }
    }

    /// A goal that was met and that the hive hasn't shown yet.
    var goalToShow: WeeklyGoal? {
        guard let goal = week?.goal, goal.isMet, !goal.metSeen else { return nil }
        return goal
    }
}
