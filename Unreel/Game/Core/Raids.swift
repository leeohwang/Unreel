import Foundation

/// The weekly wasp raid. Wasps are sighted on Wednesday and land on Saturday, so there
/// are days to prepare. Guard Posts, guard bees and propolis walls hold them off. What
/// gets through takes a small, capped share of the nectar in the cells, and nothing else:
/// no honey, no bees, no chambers.
struct WaspRaid: Codable, Equatable, Identifiable {
    var id = UUID()
    var sightedAt: Date
    var landsAt: Date
    /// How many wasps are coming. Fixed when they are sighted, so the target doesn't move.
    var wasps: Int
}

/// How a raid went.
struct RaidOutcome: Codable, Equatable, Identifiable {
    var id = UUID()
    var landedAt: Date
    var wasps: Int
    /// The hive's defence when they landed.
    var defence: Int
    /// Wasps the defence turned away (all of them when `defence >= wasps`).
    var turnedAway: Int
    var nectarLost: Double
    /// Honey the hive earned for driving every wasp off.
    var honeyWon: Double
    /// False until the hive has shown it.
    var seen = false

    var drivenOff: Bool { turnedAway >= wasps }
}

/// What the hive's defence is made of, for the screen that explains it.
struct RaidDefence: Equatable {
    /// Points from Guard Posts (their levels, halved for posts that watch over no stores).
    var posts: Int
    /// Points from guard bees.
    var guards: Int
    /// Wall pieces close enough to the stores to count.
    var walls: Int
    /// Guard Posts standing too far from any stores to count in full.
    var idlePosts: Int
    /// The share of nectar wasps could take at most, after walls.
    var lossCap: Double

    var total: Int { posts + guards }
}

/// The numbers raids run on. Starting guesses, to be tuned after play testing.
enum RaidBalance {
    /// Sighted on Wednesday morning, landing on Saturday afternoon (days count from Monday).
    static let sightedDay = 2
    static let sightedHour = 9
    static let landsDay = 5
    static let landsHour = 17
    /// A new hive is left alone until it is this old when the wasps would be sighted.
    static let minHiveAge: TimeInterval = 3 * 86400
    /// A raid nobody saw land within this long is forgotten, so a long break costs nothing.
    static let forgetAfter: TimeInterval = 7 * 86400

    /// Wasps by Queen's Chamber level.
    static func wasps(chamberLevel: Int) -> Int { [4, 7, 16, 28, 44][min(max(chamberLevel, 1), 5) - 1] }

    static let pointsPerPostLevel = 4
    static let pointsPerGuard = 1
    /// A Guard Post watches over stores within this many cells.
    static let postReach = 5
    /// A wall piece counts when it stands within this many cells of the stores.
    static let wallReach = 2

    /// The most a raid can take: this share of the nectar in the cells.
    static let maxLossShare = 0.10
    /// Each counted wall piece cuts that share by this fraction of itself, up to `maxWallCut`.
    static let wallCut = 0.03
    static let maxWallCut = 0.6

    /// Honey for driving every wasp off, per Queen's Chamber level.
    static let honeyPerChamberLevel: Double = 20
}

extension GameState {
    // MARK: Defence

    /// Bees on guard duty: the guards of the colony's roster (Roles.swift).
    var raidGuardCount: Int { guardBees }

    /// Cells of the chambers wasps are after.
    private var storeCells: [Hex] {
        structures.filter { ($0.kind == .nectarCells || $0.kind == .honeyStores) && $0.level > 0 }.flatMap(\.cells)
    }

    private func near(_ cells: [Hex], _ stores: [Hex], within reach: Int) -> Bool {
        cells.contains { cell in stores.contains { $0.distance(to: cell) <= reach } }
    }

    /// The hive's defence as it stands now.
    var raidDefence: RaidDefence {
        let stores = storeCells
        var points = 0
        var idle = 0
        for post in structures where post.kind == .guardPost && post.level > 0 {
            let full = post.level * RaidBalance.pointsPerPostLevel
            if near(post.cells, stores, within: RaidBalance.postReach) {
                points += full
            } else {
                points += full / 2
                idle += 1
            }
        }
        let walls = structures.filter { $0.kind == .wall && near($0.cells, stores, within: RaidBalance.wallReach) }.count
        let cut = min(RaidBalance.maxWallCut, Double(walls) * RaidBalance.wallCut)
        return RaidDefence(posts: points, guards: raidGuardCount * RaidBalance.pointsPerGuard, walls: walls,
                           idlePosts: idle, lossCap: RaidBalance.maxLossShare * (1 - cut))
    }

    /// What wasps can get at: nectar at the gate and everything in the Nectar Cells, ripe honey
    /// that was never collected included. Honey in the stores is safe.
    var raidable: Double { nectar + nectarWaiting + waiting(.honey) }

    /// What a raid of `wasps` would take if it landed right now.
    func raidLoss(wasps: Int) -> Double {
        let defence = raidDefence
        let through = 1 - min(1, Double(defence.total) / Double(max(wasps, 1)))
        return (raidable * defence.lossCap * through).rounded(.down)
    }

    // MARK: The week's raid

    /// The raid on its way, if the wasps have been sighted.
    var raidComing: WaspRaid? { week?.raid }

    /// The last raid, while the hive hasn't shown how it went.
    var raidToShow: RaidOutcome? {
        guard let last = week?.lastRaid, !last.seen else { return nil }
        return last
    }

    mutating func markRaidSeen() {
        guard var current = week, current.lastRaid != nil else { return }
        current.lastRaid?.seen = true
        week = current
    }

    /// Wasps are sighted once the week reaches Wednesday morning. A hive that is opened
    /// for the first time after the landing hour gets no raid that week: none lands unannounced.
    mutating func sightRaidIfDue(now: Date, calendar: Calendar = .current) {
        // In a hive's first week the wasps come on their own day (FirstWeek.swift).
        guard var current = week, current.raid == nil, !current.raidSettled, !firstWeekActive else { return }
        let sighted = GameState.weekMoment(day: RaidBalance.sightedDay, hour: RaidBalance.sightedHour, inWeekOf: now, calendar: calendar)
        let lands = GameState.weekMoment(day: RaidBalance.landsDay, hour: RaidBalance.landsHour, inWeekOf: now, calendar: calendar)
        guard now >= sighted else { return }
        if now >= lands || sighted.timeIntervalSince(createdAt) < RaidBalance.minHiveAge {
            current.raidSettled = true
        } else {
            current.raid = WaspRaid(sightedAt: sighted, landsAt: lands, wasps: RaidBalance.wasps(chamberLevel: level(.queensChamber)))
        }
        week = current
    }

    /// Lands the raid when its time has come.
    mutating func landRaidIfDue(now: Date, calendar: Calendar = .current) {
        guard var current = week, let raid = current.raid, now >= raid.landsAt else { return }
        current.raid = nil
        current.raidSettled = true
        guard now.timeIntervalSince(raid.landsAt) <= RaidBalance.forgetAfter else {
            week = current
            return
        }
        let defence = raidDefence
        let lost = min(raidable, raidLoss(wasps: raid.wasps))
        var outcome = RaidOutcome(landedAt: raid.landsAt, wasps: raid.wasps, defence: defence.total,
                                  turnedAway: min(raid.wasps, defence.total), nectarLost: lost, honeyWon: 0)
        // Waiting foragers lose theirs first: it was never stored.
        let fromWaiting = min(nectarWaiting, lost)
        nectarWaiting -= fromWaiting
        let fromNectar = min(nectar, lost - fromWaiting)
        nectar -= fromNectar
        ripeHoney = max(0, waiting(.honey) - (lost - fromWaiting - fromNectar))
        settleNectar(nectar + nectarWaiting)
        if outcome.drivenOff {
            outcome.honeyWon = max(0, min(honeyCap - honey, RaidBalance.honeyPerChamberLevel * Double(max(1, level(.queensChamber)))))
            honey += outcome.honeyWon
            current.raidsDrivenOff += 1
        }
        current.lastRaid = outcome
        week = current
    }

    /// For testing on a phone: wasps that land in a few seconds.
    mutating func debugRaid(now: Date, inSeconds: TimeInterval = 8) {
        var current = week ?? WeekState(start: GameState.day(of: GameState.weekStart(of: now), calendar: .current))
        current.raid = WaspRaid(sightedAt: now, landsAt: now.addingTimeInterval(inSeconds),
                                wasps: RaidBalance.wasps(chamberLevel: level(.queensChamber)))
        current.raidSettled = false
        week = current
    }

    // MARK: Alerts

    /// Notifications for the week: the sighting and the landing.
    func weekAlerts(now: Date, calendar: Calendar = .current) -> [PlannedAlert] {
        guard introDone else { return [] }
        if let raid = week?.raid {
            let day = GameState.day(of: raid.landsAt, calendar: calendar)
            return [PlannedAlert(id: "raid-\(day)", fireAt: raid.landsAt, title: "The wasps are here",
                                 body: "\(raid.wasps) wasps reached the hive. See how your guards did.")]
        }
        guard week?.raidSettled != true, !firstWeekActive else { return [] }
        let sighted = GameState.weekMoment(day: RaidBalance.sightedDay, hour: RaidBalance.sightedHour, inWeekOf: now, calendar: calendar)
        guard sighted > now, sighted.timeIntervalSince(createdAt) >= RaidBalance.minHiveAge else { return [] }
        return [PlannedAlert(id: "wasps-\(GameState.day(of: sighted, calendar: calendar))", fireAt: sighted,
                             title: "Wasps sighted", body: "They land on Saturday. Check your Guard Posts.")]
    }
}
