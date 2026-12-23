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

    /// Honey and build time to take `kind` to `level`. Level 1 is the first build.
    static func cost(_ kind: StructureKind, toLevel level: Int) -> (honey: Double, seconds: TimeInterval) {
        if level <= 1 {
            switch kind {
            case .broodNursery: return (40, 60)
            case .ripeningGallery: return (60, 3 * 60)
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
