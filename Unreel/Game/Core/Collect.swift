import Foundation

// Collecting. What the hive makes over time does not go straight to the stores: it waits
// in the chamber that made it, up to a limit that grows with that chamber's level, until
// the player taps it. A full chamber makes nothing more until it is emptied, and nothing
// that does not fit in the stores is ever thrown away: it simply stays where it is.
//
// - Honey ripens inside the Nectar Cells and waits there as ripe honey. Nectar and ripe
//   honey share the cells' room, so cells full of ripe honey leave foragers waiting outside.
// - Pollen from locked hours waits at the Queen's Chamber.

/// What can wait on the comb to be collected.
enum Harvest: String, Codable, CaseIterable, Hashable {
    case honey, pollen

    /// The kind of chamber it waits in.
    var chamber: StructureKind {
        switch self {
        case .honey: return .nectarCells
        case .pollen: return .queensChamber
        }
    }
}

extension Balance {
    /// Pollen the Queen's Chamber holds before foragers stop bringing more: twelve locked
    /// hours at level 1.
    static func pollenHold(chamberLevel: Int) -> Double { 60 * Double(max(1, chamberLevel)) }
    /// A chamber shows it has something to collect from this much on (or when it is full).
    static let collectWorthwhile: Double = 5
}

extension GameState {
    /// How much of `what` is waiting on the comb.
    func waiting(_ what: Harvest) -> Double {
        switch what {
        case .honey: return ripeHoney ?? 0
        case .pollen: return pollenWaiting ?? 0
        }
    }

    /// The most of `what` that can wait before the chamber stops making more.
    func hold(_ what: Harvest) -> Double {
        switch what {
        case .honey: return nectarCap
        case .pollen: return Balance.pollenHold(chamberLevel: level(.queensChamber))
        }
    }

    /// Whether the chamber can make no more of `what` until it is collected.
    func isHoldFull(_ what: Harvest) -> Bool {
        switch what {
        // The cells are shared with fresh nectar: they are "full" once ripe honey fills them.
        case .honey: return waiting(.honey) >= hold(.honey) - 0.5
        case .pollen: return waiting(.pollen) >= hold(.pollen) - 0.5
        }
    }

    /// Room left in the stores for `what`.
    func storeRoom(_ what: Harvest) -> Double {
        switch what {
        case .honey: return max(0, honeyCap - honey)
        case .pollen: return max(0, pollenCap - pollen)
        }
    }

    /// Whether the chamber should show that it has `what` to collect.
    func showsCollect(_ what: Harvest) -> Bool {
        let amount = waiting(what)
        return amount >= 1 && (amount >= Balance.collectWorthwhile || isHoldFull(what))
    }

    /// Whether a tap would move nothing because the stores have no room.
    func storesFull(for what: Harvest) -> Bool { storeRoom(what) < 1 }

    /// Carries what is waiting into the stores, as far as there is room; the rest stays in
    /// the chamber. Returns how much was moved. Call `advance(to:)` first.
    @discardableResult
    mutating func collect(_ what: Harvest) -> Double {
        let moved = min(waiting(what), storeRoom(what))
        guard moved > 0 else { return 0 }
        switch what {
        case .honey:
            honey += moved
            ripeHoney = max(0, waiting(.honey) - moved)
            // Emptied cells let waiting foragers unload.
            settleNectar(nectar + nectarWaiting)
        case .pollen:
            pollen += moved
            pollenWaiting = max(0, waiting(.pollen) - moved)
        }
        return moved
    }

    /// Room in the Nectar Cells for fresh nectar: what ripe honey has not taken.
    var nectarRoom: Double { max(0, nectarCap - waiting(.honey)) }

    /// Puts as much nectar as fits into the cells and leaves the rest with waiting foragers.
    mutating func settleNectar(_ total: Double) {
        nectar = min(nectarRoom, max(0, total))
        nectarWaiting = max(0, total - nectar)
    }
}
