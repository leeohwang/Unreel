import Foundation

// What comes next, worked out from the hive as it is. Nothing here is saved.
//
// - `nextGoal`: the one thing to save honey for.
// - `openPlots`: the empty plots on the comb where chambers are still missing.
// - `raidOutlook`: when wasps will be at the hive, whether or not they have been sighted.

/// The thing the player is saving for: the next step towards a higher Queen's Chamber.
struct NextGoal: Equatable {
    var kind: StructureKind
    var toLevel: Int
    /// The structure to upgrade, or nil for a new one.
    var structureID: UUID?
    var honey: Double
    var share: Double
    /// The honey is there and a builder team is free.
    var isReady: Bool
}

/// A place on the comb for a chamber the hive doesn't have yet.
struct OpenPlot: Equatable {
    var kind: StructureKind
    var at: Hex
    var honey: Double
    /// The Queen's Chamber level that opens it, or nil when it can be built now.
    var opensAt: Int?
}

/// The next wasps.
struct RaidOutlook: Equatable {
    var wasps: Int
    var landsAt: Date
    /// They have been seen, so their number is certain and they are on their way.
    var isSighted: Bool
}

extension Balance {
    /// More empty plots than this would crowd the comb: a third one ends up under the tabs or the cards.
    static let mostPlots = 2
    static let mostLockedPlots = 2
}

extension GameState {
    // MARK: The next goal

    var nextGoal: NextGoal? {
        guard introDone else { return nil }
        if let queen = structures.first(where: { $0.kind == .queensChamber && $0.level > 0 }), build(for: queen.id) == nil,
           queen.level < Balance.maxLevel(.queensChamber) {
            let missing = Balance.chamberNeeds(forLevel: queen.level + 1).filter { level($0.key) < $0.value }
            if missing.isEmpty { return goal(.queensChamber, upgrading: queen) }
            // In the order lists show them, passing over what builders are already at.
            for kind in StructureKind.chambers where missing[kind] != nil {
                guard let best = structures.filter({ $0.kind == kind }).max(by: { $0.level < $1.level }) else { return goal(kind, upgrading: nil) }
                if best.level > 0, build(for: best.id) == nil { return goal(kind, upgrading: best) }
            }
        }
        // Nothing left to do for the queen right now: the cheapest thing that honey alone can buy.
        var others: [NextGoal] = []
        for s in structures where !s.kind.isInstant && isOnlyWaitingForHoney(upgradeBlock(s.id)) { others.append(goal(s.kind, upgrading: s)) }
        for kind in StructureKind.chambers where isOnlyWaitingForHoney(placeBlock(kind)) { others.append(goal(kind, upgrading: nil)) }
        if let cheapest = others.min(by: { $0.honey < $1.honey }) { return cheapest }
        // Builders are at the last thing the queen needs: her next level is what to save for meanwhile.
        guard let queen = structures.first(where: { $0.kind == .queensChamber && $0.level > 0 }), build(for: queen.id) == nil,
              queen.level < Balance.maxLevel(.queensChamber) else { return nil }
        var next = goal(.queensChamber, upgrading: queen)
        next.isReady = false
        return next
    }

    private func isOnlyWaitingForHoney(_ block: BuildBlock?) -> Bool {
        switch block {
        case nil, .notEnoughHoney?, .noFreeBuilders?: return true
        default: return false
        }
    }

    private func goal(_ kind: StructureKind, upgrading s: Structure?) -> NextGoal {
        let toLevel = (s?.level ?? 0) + 1
        let cost = Balance.cost(kind, toLevel: toLevel).honey
        return NextGoal(kind: kind, toLevel: toLevel, structureID: s?.id, honey: cost, share: min(1, max(0, honey / max(cost, 1))),
                        isReady: honey >= cost && freeBuilderTeams > 0)
    }

    // MARK: Empty plots

    /// Where the hive's missing chambers would stand: first those that can be built now, then
    /// the ones the next useful Queen's Chamber level opens.
    var openPlots: [OpenPlot] {
        guard introDone else { return [] }
        let chamber = level(.queensChamber)
        let kinds = StructureKind.chambers.filter { $0 != .queensChamber }
        var wanted: [(kind: StructureKind, opensAt: Int?)] = kinds
            .filter { count($0) < Balance.maxCount($0, chamberLevel: chamber) }
            // Kinds the hive has none of come first.
            .sorted { min(count($0), 1) < min(count($1), 1) }
            .map { ($0, nil) }
        if chamber < Balance.maxLevel {
            for later in (chamber + 1)...Balance.maxLevel {
                let opened = kinds.filter { kind in
                    !wanted.contains { $0.kind == kind } && count(kind) < Balance.maxCount(kind, chamberLevel: later)
                }
                guard !opened.isEmpty else { continue }
                wanted += opened.sorted { min(count($0), 1) < min(count($1), 1) }.prefix(Balance.mostLockedPlots).map { ($0, later) }
                break
            }
        }
        var plots: [OpenPlot] = []
        var held = Set<Hex>()
        // Home shows the chambers just above the tabs, so a plot in front of them all would be under the tabs.
        // Home may leave out a Guard Post at the gate, so it doesn't count.
        let lowest = structures.filter { !$0.kind.isInstant && $0.kind != .guardPost }.flatMap { s in Balance.footprint(s.kind).map { ($0 + s.at).r } }.max()
        for want in wanted.prefix(Balance.mostPlots) {
            guard let at = suggestedSpot(for: want.kind, avoiding: held, aboveRow: lowest) else { continue }
            held.formUnion(Balance.footprint(want.kind).map { $0 + at })
            plots.append(OpenPlot(kind: want.kind, at: at, honey: Balance.cost(want.kind, toLevel: 1).honey, opensAt: want.opensAt))
        }
        return plots
    }

    // MARK: The next wasps

    /// Wasps on their way, or else the ones that will be sighted next. Nil while the first
    /// week has not come to the wasps, or has its own raid behind it.
    func raidOutlook(now: Date, calendar: Calendar = .current) -> RaidOutlook? {
        guard introDone, unlocked(.raids) else { return nil }
        if let raid = raidComing { return RaidOutlook(wasps: raid.wasps, landsAt: raid.landsAt, isSighted: true) }
        guard !firstWeekActive else { return nil }
        let wasps = RaidBalance.wasps(chamberLevel: level(.queensChamber))
        let monday = calendar.startOfDay(for: GameState.weekStart(of: now, calendar: calendar))
        for ahead in 0..<3 {
            guard let start = calendar.date(byAdding: .day, value: ahead * 7, to: monday) else { continue }
            let noon = start.addingTimeInterval(12 * 3600)
            let sighted = GameState.weekMoment(day: RaidBalance.sightedDay, hour: RaidBalance.sightedHour, inWeekOf: noon, calendar: calendar)
            let lands = GameState.weekMoment(day: RaidBalance.landsDay, hour: RaidBalance.landsHour, inWeekOf: noon, calendar: calendar)
            if ahead == 0, week?.raidSettled == true || now >= sighted { continue }
            if sighted.timeIntervalSince(createdAt) < RaidBalance.minHiveAge { continue }
            return RaidOutlook(wasps: wasps, landsAt: lands, isSighted: false)
        }
        return nil
    }

    #if DEBUG
    /// For testing on a phone: wasps sighted, landing tomorrow.
    mutating func debugSightRaid(now: Date) { debugRaid(now: now, inSeconds: 20 * 3600) }
    #endif
}
