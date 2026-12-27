import Foundation

/// Every number the game's economy runs on, in one place. These are starting
/// guesses from the design doc and are meant to be tuned after play testing.
/// Nothing in this folder imports UI frameworks, so it also builds with `swift test`.
enum Balance {
    // MARK: Tasks

    /// Nectar for one finished task, by how it was confirmed.
    static func nectar(for confirm: Confirmation, plannedAhead: Bool) -> Double {
        switch confirm {
        case .measured: return 60
        case .proven: return 40
        case .selfReported: return plannedAhead ? 30 : 20
        }
    }
    /// Self-reported tasks past this many a day pay only a token amount.
    static let selfReportedFullPayPerDay = 6
    static let selfReportedOverLimitNectar: Double = 5
    /// A task can't be ticked the moment it is written...
    static let minAgeBeforeTick: TimeInterval = 15 * 60
    /// ...or right after the previous tick.
    static let minGapBetweenTicks: TimeInterval = 30 * 60
    /// A repeating task kept seven days in a row pays this once per week kept.
    static let habitWeekBonusNectar: Double = 50
    /// Every bee adds this share to each forager trip, up to `maxForagerBonus`.
    static let foragerBonusPerBee = 0.005
    static let maxForagerBonus = 0.5
    /// Foragers come back this long after a task is ticked.
    static let tripMinutes = 20...60

    // MARK: Ripening, pollen, brood

    static let baseRipenPerHour: Double = 15
    /// Each Ripening Gallery level adds this share to the ripening rate.
    static let ripenBonusPerGalleryLevel = 0.5
    static let pollenPerLockedHour: Double = 5
    static let pollenPerBee: Double = 10
    /// Bees hatched per hour for each Brood Nursery level (when there is pollen).
    static let hatchPerHourPerNurseryLevel: Double = 2

    // MARK: Streak

    /// A missed day costs this share of stored honey (at least `missedDayMinHoney`)
    /// and keeps the streak. Without that much honey the streak ends.
    static let missedDayHoneyShare = 0.10
    static let missedDayMinHoney: Double = 50
    static let streakMilestones = [1, 3, 7, 14, 30]
    static let royalJellyPerMilestone = 1

    // MARK: Night

    /// Builders work this much faster from an on-time bedtime until morning.
    static let nightShiftMultiplier = 2.0
    /// "On time" means put to bed from this long before the target bedtime...
    static let bedEarlyWindow: TimeInterval = 120 * 60
    /// ...to this long after it.
    static let bedLateWindow: TimeInterval = 30 * 60
    /// The game's day starts at this hour, so a late night still belongs to the day before.
    static let dayStartHour = 4

    // MARK: Start

    static let startingHoney: Double = 120
    static let startingBees = 10
    static let maxLevel = 5

    // MARK: Structures

    static func nectarCap(cellsLevel: Int) -> Double { 150 * Double(max(1, cellsLevel)) }
    static func honeyCap(storesLevel: Int) -> Double {
        [500, 1000, 2000, 4500, 10000][min(max(storesLevel, 1), 5) - 1]
    }
    static func pollenCap(nurseryLevel: Int) -> Double { 60 + 60 * Double(nurseryLevel) }
    static func beeCap(nurseryLevel: Int) -> Int { 20 + 20 * nurseryLevel }
    static func builderTeams(waxWorksLevel: Int) -> Int { max(1, waxWorksLevel) }

    static func pantryPollen(level: Int) -> Double { 120 * Double(level) }

    // MARK: The comb

    /// Cells from the middle of the comb to its edge: 12 rings, 469 cells.
    static let combRadius = 12
    /// The hive's entrance, at the bottom edge. Nothing can be built on or next to it.
    static let gate = Hex(-6, 12)
    static let gateClearance = 2

    /// The cells a structure covers, relative to its anchor cell.
    static func footprint(_ kind: StructureKind) -> [Hex] {
        switch kind {
        case .queensChamber:
            return [.zero] + Hex.neighbors
        case .broodNursery, .ripeningGallery, .honeyStores, .waxWorks:
            return [.zero, Hex(1, 0), Hex(0, 1), Hex(1, -1)]
        case .nectarCells, .pollenPantry, .guardPost:
            return [.zero, Hex(1, 0), Hex(0, 1)]
        case .wall, .decoration:
            return [.zero]
        }
    }

    /// Rows of cells that the Queen's Chamber covers behind its middle (see its height in HiveStructureArt).
    static func rowsHidden(chamberLevel: Int) -> Int { [4, 4, 4, 6, 7][min(max(chamberLevel, 1), 5) - 1] }

    static func maxLevel(_ kind: StructureKind) -> Int { kind.isInstant ? 1 : maxLevel }

    /// How many of `kind` the hive may hold at a Queen's Chamber level.
    static func maxCount(_ kind: StructureKind, chamberLevel: Int) -> Int {
        let l = min(max(chamberLevel, 1), maxLevel)
        switch kind {
        case .queensChamber, .broodNursery, .ripeningGallery, .waxWorks: return 1
        case .nectarCells, .honeyStores, .guardPost: return 1 + (l - 1) / 2
        case .pollenPantry: return (l - 1) / 2
        case .wall: return [0, 0, 15, 25, 40][l - 1]
        case .decoration: return [5, 10, 15, 22, 30][l - 1]
        }
    }

    static let decorationVariants = 8
    static let clearHoney: Double = 15
    static let clearSeconds: TimeInterval = 60
    static let clearPollen: Double = 5

    /// The looks of old chambers in ruins, and which chamber each was.
    static let ruins: [Int: StructureKind] = [5: .honeyStores, 6: .guardPost]

    /// What bringing an old chamber back costs. Dearer than a new one, because it comes on top of
    /// what the Queen's Chamber allows.
    static func repair(_ kind: StructureKind) -> (honey: Double, seconds: TimeInterval) {
        kind == .guardPost ? (120, 20 * 60) : (150, 30 * 60)
    }

    /// The cells an obstacle covers. Twigs, pebbles and leaves (0 to 2) lie on one; a rock (3)
    /// and a boulder (4) take as much room as a small and a middling chamber.
    static func obstacleFootprint(_ look: Int) -> [Hex] {
        switch look {
        case 3: return footprint(.nectarCells)
        case 4: return footprint(.honeyStores)
        default: return ruins[look].map { footprint($0) } ?? [.zero]
        }
    }

    /// What clearing an obstacle away costs, how long it takes one builder team, and the pollen under it.
    static func clearing(_ look: Int) -> (honey: Double, seconds: TimeInterval, pollen: Double) {
        switch look {
        case 3: return (40, 5 * 60, 15)
        case 4: return (80, 20 * 60, 30)
        default: return (clearHoney, clearSeconds, clearPollen)
        }
    }

    /// What a new hive starts with.
    static var startingStructures: [Structure] {
        [Structure(kind: .queensChamber, level: 1, at: .zero),
         Structure(kind: .waxWorks, level: 1, at: Hex(3, -2)),
         Structure(kind: .honeyStores, level: 1, at: Hex(-4, 2)),
         Structure(kind: .nectarCells, level: 1, at: Hex(-1, 3))]
    }
    /// Where the chambers of a hive from before free placement are put.
    static let legacyPlaces: [StructureKind: Hex] = [
        .queensChamber: .zero, .waxWorks: Hex(3, -2), .honeyStores: Hex(-4, 2), .nectarCells: Hex(-1, 3),
        .broodNursery: Hex(2, 2), .ripeningGallery: Hex(-2, -3),
    ]

    /// Twigs, pebbles and leaves near the comb's edge, well away from the chambers, so the
    /// middle of the hive stays clear. The same for every new hive.
    static let startingObstacleCount = 24
    static let obstacleInnerRing = 8
    static var startingObstacles: [Obstacle] {
        var out: [Obstacle] = []
        var seed: UInt64 = 0x9E3779B97F4A7C15
        func next() -> Int {
            seed = seed &* 6364136223846793005 &+ 1442695040888963407
            return Int(seed >> 33)
        }
        var taken = Set<Hex>()
        var tries = 0
        while out.count < startingObstacleCount, tries < 2000 {
            tries += 1
            let q = next() % (2 * combRadius + 1) - combRadius
            let r = next() % (2 * combRadius + 1) - combRadius
            let hex = Hex(q, r)
            let ring = hex.distance(to: .zero)
            guard ring >= obstacleInnerRing, ring <= combRadius, hex.distance(to: gate) > gateClearance + 1, !taken.contains(hex) else { continue }
            taken.insert(hex)
            out.append(Obstacle(look: next() % 3, at: hex))
        }
        return out
    }

    /// Big rocks lie closer in than the small litter, where the player sees them (and sees the bees
    /// struggle with them) from the usual distance, but off the ground the first chambers need.
    /// A hive gets the first `rockCount` of these that are free.
    static let rockCount = 5
    /// The old Honey Stores and the old Guard Post, each with other places for when the first is taken.
    /// On the upper right, the one side of the usual view with no buttons over it.
    static let ruinPlaces: [(look: Int, at: [Hex])] = [
        (5, [Hex(6, -1), Hex(7, -2), Hex(-4, -4), Hex(-1, -7), Hex(-10, 3), Hex(8, 0), Hex(3, 6), Hex(4, -9)]),
        (6, [Hex(6, -6), Hex(6, -5), Hex(-8, 0), Hex(-9, 3), Hex(8, -5), Hex(2, 7), Hex(-2, -8), Hex(9, 1)]),
    ]
    static let rockPlaces: [Obstacle] = [
        Obstacle(look: 4, at: Hex(4, 3)), Obstacle(look: 4, at: Hex(-8, 7)), Obstacle(look: 3, at: Hex(-7, 4)),
        Obstacle(look: 3, at: Hex(-3, -5)), Obstacle(look: 3, at: Hex(-8, 0)),
        // For hives that have built on some of those.
        Obstacle(look: 3, at: Hex(2, 7)), Obstacle(look: 3, at: Hex(2, -7)),
        Obstacle(look: 3, at: Hex(-2, -6)), Obstacle(look: 3, at: Hex(-10, 5)), Obstacle(look: 3, at: Hex(5, 5)),
        Obstacle(look: 3, at: Hex(9, -7)), Obstacle(look: 3, at: Hex(-9, -1)), Obstacle(look: 3, at: Hex(4, -10)),
        Obstacle(look: 3, at: Hex(-11, 7)), Obstacle(look: 3, at: Hex(-5, -5)), Obstacle(look: 3, at: Hex(9, 1)), Obstacle(look: 3, at: Hex(-1, -9)),
    ]

    /// Honey and build time to take `kind` to `level`. Level 1 is the first build.
    static func cost(_ kind: StructureKind, toLevel level: Int) -> (honey: Double, seconds: TimeInterval) {
        if level <= 1 {
            switch kind {
            case .broodNursery: return (40, 60)
            case .ripeningGallery: return (60, 3 * 60)
            case .guardPost: return (40, 60)
            case .pollenPantry: return (60, 3 * 60)
            case .wall: return (10, 0)
            case .decoration: return (15, 0)
            default: return (40, 5 * 60)
            }
        }
        let honey: [Double] = [120, 400, 1000, 2000]
        let seconds: [TimeInterval] = [15 * 60, 3 * 3600, 10 * 3600, 20 * 3600]
        let i = min(level, maxLevel) - 2
        let weight: Double
        switch kind {
        case .queensChamber: weight = 1.5
        case .waxWorks: weight = 1.25
        default: weight = 1
        }
        return (honey[i] * weight, seconds[i] * (kind == .queensChamber ? 1.2 : 1))
    }

    /// What the Queen's Chamber needs before it can go to `level`. Every other
    /// structure can go no higher than the chamber's own level.
    static func chamberNeeds(forLevel level: Int) -> [StructureKind: Int] {
        if level <= 2 { return [.broodNursery: 1, .ripeningGallery: 1] }
        return [.honeyStores: level - 1, .waxWorks: level - 1, .broodNursery: level - 1]
    }
}
