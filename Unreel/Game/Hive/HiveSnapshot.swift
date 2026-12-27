import Foundation

/// Everything the scene needs to draw, copied out of the game state by SwiftUI.
struct HiveSnapshot: Equatable {
    struct Item: Equatable, Identifiable {
        var id: UUID
        var kind: StructureKind
        /// 0 while it is being built for the first time.
        var level: Int
        var at: Hex
        /// Which decoration it is. For a chamber: 1 when it was a ruin.
        var variant: Int
        /// 0...1 while being built or upgraded, otherwise nil.
        var progress: Double?
        /// The countdown over the building, such as "3:20:05".
        var timeLeft = ""
    }

    /// A twig, pebble, leaf, rock or ruin.
    struct Twig: Equatable, Identifiable {
        var id: UUID
        var look: Int
        var at: Hex
        /// 0...1 while builders clear it, otherwise nil.
        var progress: Double?
        var timeLeft = ""

        var cells: [Hex] { Balance.obstacleFootprint(look).map { $0 + at } }
        var isRuin: Bool { Balance.ruins[look] != nil }
        /// Rocks and ruins.
        var isBig: Bool { look >= 3 }
    }

    var items: [Item]
    var twigs: [Twig]
    var bees: Int
    var trips: [UUID]
    var hasNectar: Bool
    var foragersWaiting: Bool
    var isAsleep: Bool
    /// How fast the bees go about their work; 1 is normal.
    var pace: Double
    var reduceMotion: Bool
    /// The hive is in its winter cluster.
    var isWintering = false
    /// How many bees have each job. Off duty, they are dressed for it.
    var trades: [BeeRole: Int] = [:]
    /// Builder teams with nothing to do.
    var freeBuilders = 0
    /// What waits on the comb to be collected.
    var harvests: [Waiting] = []

    /// Something a chamber has ready for the player.
    struct Waiting: Equatable {
        var what: Harvest
        /// The chamber can hold no more, so it has stopped making any.
        var isFull: Bool
        /// The stores have no room, so a tap would move nothing.
        var isBlocked: Bool
    }

    func level(_ kind: StructureKind) -> Int { items.filter { $0.kind == kind }.map(\.level).max() ?? 0 }

    /// The finished structures of a kind.
    func built(_ kind: StructureKind) -> [Item] { items.filter { $0.kind == kind && $0.level > 0 } }

    func hasSamePlaces(as other: HiveSnapshot) -> Bool {
        items.count == other.items.count && twigs.count == other.twigs.count
            && zip(items, other.items).allSatisfy { $0.id == $1.id && $0.at == $1.at }
            && zip(twigs, other.twigs).allSatisfy { $0.id == $1.id && $0.at == $1.at }
    }
}

/// Something being set down on the comb: a new structure, or one that is being moved.
struct HivePlacement: Equatable {
    var kind: StructureKind
    /// Which decoration.
    var variant = 0
    /// The structure being moved, or nil for a new one.
    var moving: UUID?
    /// The anchor cell it is over now.
    var at: Hex
    /// Whether it can be set down there.
    var fits = false
}

/// What a tap in the world can land on.
enum HiveTarget: Equatable {
    case structure(UUID)
    case obstacle(UUID)
}
