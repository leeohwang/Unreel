import Foundation
#if canImport(CoreGraphics)
import CoreGraphics
#endif

/// What stands where on the comb, and the ways around it. A new map is made whenever
/// something is built, moved or cleared; the paths found on it are kept, so bees that
/// go the same way again cost nothing.
final class HiveMap {
    struct Block: Equatable {
        var id: UUID
        var kind: StructureKind
        var at: Hex
    }

    let blocks: [Block]
    /// Free cells near the chambers that can be reached on foot, for bees with time on their hands.
    let strollCells: [Hex]
    /// Free cells around the Queen's Chamber, nearest first, clear of doors and level badges.
    let sleepCells: [Hex]

    private let owner: [Hex: UUID]
    private let twigs: Set<Hex>
    private var doors: [UUID: Hex] = [:]
    private var paths: [Trip: [Hex]?] = [:]

    private struct Trip: Hashable {
        var from: Hex
        var to: Hex
    }

    /// Longer ways than this are flown.
    static let longestWalk = 14

    static let allCells: [Hex] = {
        var cells: [Hex] = []
        for r in -Balance.combRadius...Balance.combRadius {
            for q in -Balance.combRadius...Balance.combRadius where Hex(q, r).distance(to: .zero) <= Balance.combRadius {
                cells.append(Hex(q, r))
            }
        }
        return cells
    }()

    init(blocks: [Block] = [], obstacles: [Hex] = []) {
        self.blocks = blocks
        twigs = Set(obstacles)
        var owner: [Hex: UUID] = [:]
        for block in blocks { for cell in Balance.footprint(block.kind) { owner[cell + block.at] = block.id } }
        self.owner = owner

        let taken = Set(owner.keys).union(twigs)
        let reachable = HiveMap.flood(from: Balance.gate, avoiding: taken)

        // Doors: next to the footprint, on the side of the gate.
        for block in blocks where !block.kind.isInstant {
            let cells = Set(Balance.footprint(block.kind).map { $0 + block.at })
            let middle = HiveLayout.point(block.kind, at: block.at)
            var best: Hex?
            var bestScore = CGFloat.greatestFiniteMagnitude
            for cell in cells {
                for step in Hex.neighbors {
                    let next = cell + step
                    guard HiveMap.isComb(next), !taken.contains(next) else { continue }
                    let p = HiveLayout.point(next)
                    // In front of the building first, then close to its middle, then towards the gate.
                    let score = (p.y - middle.y) * 2 + abs(p.x - middle.x)
                        + CGFloat(next.distance(to: Balance.gate)) * 6 + (reachable.contains(next) ? 0 : 400)
                    if score < bestScore { (best, bestScore) = (next, score) }
                }
            }
            if let best { doors[block.id] = best }
        }
        let doorCells = Set(doors.values)

        let built = blocks.filter { !$0.kind.isInstant }.flatMap { block in Balance.footprint(block.kind).map { $0 + block.at } }
        strollCells = HiveMap.allCells.filter { cell in
            reachable.contains(cell) && built.contains { $0.distance(to: cell) <= 3 }
        }
        let heart = blocks.first { $0.kind == .queensChamber }?.at ?? .zero
        let free = HiveMap.allCells.filter { !taken.contains($0) && !doorCells.contains($0) && $0.distance(to: Balance.gate) > 1 }
        let nearest = Array(free.sorted {
            let a = $0.distance(to: heart), b = $1.distance(to: heart)
            // Within a ring, the front comes first, where nothing hides a sleeping bee.
            return a != b ? a < b : ($0.r != $1.r ? $0.r > $1.r : $0.q < $1.q)
        }.prefix(96))
        // Every other one first, so the sleepers have room around them.
        sleepCells = nearest.indices.filter { $0 % 2 == 0 }.map { nearest[$0] } + nearest.indices.filter { $0 % 2 == 1 }.map { nearest[$0] }
    }

    static func isComb(_ hex: Hex) -> Bool { hex.distance(to: .zero) <= Balance.combRadius }

    /// Whether a bee can walk here.
    func isFree(_ hex: Hex) -> Bool { HiveMap.isComb(hex) && owner[hex] == nil && !twigs.contains(hex) }

    /// The structure on a cell.
    func structure(on hex: Hex) -> UUID? { owner[hex] }

    /// The same rule as `GameState.fits`, for the picture while something is being placed.
    func fits(_ kind: StructureKind, at: Hex, moving id: UUID?) -> Bool {
        Balance.footprint(kind).allSatisfy { cell in
            let hex = cell + at
            guard GameState.isBuildable(hex), !twigs.contains(hex) else { return false }
            guard let there = owner[hex] else { return true }
            return there == id
        }
    }

    /// The free cell in front of a structure, or nil when it is walled in.
    func door(of id: UUID) -> Hex? { doors[id] }

    // MARK: Paths

    private static func flood(from start: Hex, avoiding taken: Set<Hex>) -> Set<Hex> {
        guard !taken.contains(start) else { return [] }
        var seen: Set<Hex> = [start]
        var queue = [start]
        var i = 0
        while i < queue.count {
            let here = queue[i]
            i += 1
            for step in Hex.neighbors {
                let next = here + step
                guard isComb(next), !taken.contains(next), seen.insert(next).inserted else { continue }
                queue.append(next)
            }
        }
        return seen
    }

    /// The cells to walk over from one cell to another, both included, or nil if
    /// there is no way or it is too long to walk.
    func path(from: Hex, to: Hex) -> [Hex]? {
        let trip = Trip(from: from, to: to)
        if let known = paths[trip] { return known }
        let found = findPath(from: from, to: to)
        paths[trip] = found
        return found
    }

    private func findPath(from: Hex, to: Hex) -> [Hex]? {
        guard isFree(from), isFree(to), from.distance(to: to) <= HiveMap.longestWalk else { return nil }
        // Steps left to the goal, spreading out from it until the start is reached.
        var left: [Hex: Int] = [to: 0]
        var queue = [to]
        var i = 0
        while i < queue.count, left[from] == nil {
            let here = queue[i]
            i += 1
            let steps = left[here] ?? 0
            guard steps < HiveMap.longestWalk else { continue }
            for step in Hex.neighbors {
                let next = here + step
                guard left[next] == nil, isFree(next) else { continue }
                left[next] = steps + 1
                queue.append(next)
            }
        }
        guard var steps = left[from] else { return nil }
        // Walk down the numbers, keeping as close to the straight line as possible.
        let goal = HiveLayout.point(to)
        var path = [from]
        var here = from
        while steps > 0 {
            steps -= 1
            let ways = Hex.neighbors.map { here + $0 }.filter { left[$0] == steps }
            guard let next = ways.min(by: { away($0, goal) < away($1, goal) }) else { return nil }
            path.append(next)
            here = next
        }
        return path
    }

    private func away(_ hex: Hex, _ goal: CGPoint) -> CGFloat {
        let p = HiveLayout.point(hex)
        return hypot(p.x - goal.x, (p.y - goal.y) / HiveLayout.tilt)
    }
}
