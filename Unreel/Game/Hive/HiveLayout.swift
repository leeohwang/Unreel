import SwiftUI

/// A tile of the honeycomb ground, in axial coordinates (flat-topped hexagons).
/// `q` counts columns to the right, `r` counts rows towards the viewer.
struct HexSlot: Hashable {
    var q: Int
    var r: Int
}

/// Where everything stands in the hive's world. This is the only place that knows:
/// to let the player place chambers later, replace `slots` with positions from the
/// saved game (and work out `lanes`, the paths walking bees keep to, from them).
///
/// World points have their origin in the middle of the colony, with y pointing up.
/// The ground is seen from about 3/4 above: distances into the picture are
/// shortened by `tilt`, heights are drawn straight up.
enum HiveLayout {
    static let slots: [StructureKind: HexSlot] = [
        .honeyStores: HexSlot(q: 0, r: -6),
        .broodNursery: HexSlot(q: -3, r: -1),
        .ripeningGallery: HexSlot(q: 3, r: -4),
        .queensChamber: HexSlot(q: 0, r: 0),
        .waxWorks: HexSlot(q: -3, r: 4),
        .nectarCells: HexSlot(q: 3, r: 1),
    ]
    /// The gate and landing board, where foragers leave and return.
    static let entranceSlot = HexSlot(q: 0, r: 6)

    static let tilt: CGFloat = 0.62
    /// Centre to corner of one ground tile.
    static let tileRadius: CGFloat = 60
    /// Centre to corner of the ground a structure covers: 220 points wide, 118 deep.
    static let baseRadius: CGFloat = 110

    static let worldSize = CGSize(width: 1400, height: 1960)
    static var worldRect: CGRect {
        CGRect(x: -worldSize.width / 2, y: -worldSize.height / 2, width: worldSize.width, height: worldSize.height)
    }
    /// What the camera shows when it is reset: every structure, with a little air around them.
    static let homeRect = CGRect(x: -395, y: -470, width: 790, height: 1050)

    static func slot(_ kind: StructureKind) -> HexSlot { slots[kind] ?? HexSlot(q: 0, r: 0) }

    /// The middle of a ground tile in the world.
    static func point(_ slot: HexSlot) -> CGPoint {
        CGPoint(x: tileRadius * 1.5 * CGFloat(slot.q),
                y: -tileRadius * 1.732 * tilt * (CGFloat(slot.r) + CGFloat(slot.q) / 2))
    }

    /// The middle of a structure's base.
    static func point(_ kind: StructureKind) -> CGPoint { point(slot(kind)) }
    static var entrance: CGPoint { point(entranceSlot) }

    /// Just in front of a structure's base, where its door is.
    static func door(_ kind: StructureKind) -> CGPoint {
        let p = point(kind)
        return CGPoint(x: p.x, y: p.y - 66)
    }

    /// Things lower on the screen are nearer, so they draw in front.
    static func depth(_ y: CGFloat) -> CGFloat { (worldSize.height / 2 - y) * 0.1 }

    // MARK: Paths

    /// Crossings of the paths between the structures. Walking bees only move
    /// along `lanes`, so they never walk through a building.
    static let crossings: [CGPoint] = [
        CGPoint(x: 0, y: -200), CGPoint(x: -140, y: -95), CGPoint(x: 140, y: -95),
        CGPoint(x: -140, y: 95), CGPoint(x: 140, y: 95), CGPoint(x: 0, y: 235),
        CGPoint(x: -290, y: 0), CGPoint(x: 290, y: 0), CGPoint(x: -170, y: -300),
        CGPoint(x: 170, y: -300), CGPoint(x: -170, y: 305), CGPoint(x: 170, y: 305),
        CGPoint(x: 0, y: -310),
    ]
    /// For each crossing, the crossings a bee can walk to from there.
    static let lanes: [[Int]] = [
        [1, 2, 8, 9, 12], [0, 3, 6], [0, 4, 7],
        [1, 5, 6], [2, 5, 7], [3, 4, 10, 11],
        [1, 3], [2, 4], [0, 12],
        [0, 12], [5], [5],
        [0, 8, 9],
    ]

    /// Where bees sleep: on the open floor before and behind the Queen's Chamber, clear of
    /// the level badges, with room for each bee. The nearest spots come first.
    static let sleepingSpots: [CGPoint] = {
        let middle = point(.queensChamber)
        var spots: [CGPoint] = []
        for start in [CGFloat(-160), 226] {
            for row in 0..<4 {
                let columns = row % 2 == 0 ? 5 : 4
                let line = (0..<columns).map { column -> CGPoint in
                    let i = CGFloat(column) - CGFloat(columns - 1) / 2
                    // A little out of line, so they don't look parked.
                    let shift = CGFloat((column * 7 + row * 5) % 5 - 2)
                    return CGPoint(x: middle.x + i * 58 + shift * 2.5, y: middle.y + start - CGFloat(row) * 32 + shift * 1.5)
                }
                spots += line.sorted { abs($0.x - middle.x) < abs($1.x - middle.x) }
            }
        }
        return spots
    }()

    static func nearestCrossing(to p: CGPoint) -> Int {
        var best = 0
        var bestDistance = CGFloat.greatestFiniteMagnitude
        for (i, c) in crossings.enumerated() {
            let d = hypot(c.x - p.x, c.y - p.y)
            if d < bestDistance { (best, bestDistance) = (i, d) }
        }
        return best
    }

    // MARK: Hexagons

    /// A flat-topped hexagon. It looks the same whether y points up or down.
    static func hexPath(center: CGPoint = .zero, radius: CGFloat, tilt: CGFloat = 1) -> CGPath {
        let path = CGMutablePath()
        for i in 0..<6 {
            let angle = CGFloat(i) * .pi / 3
            let point = CGPoint(x: center.x + radius * cos(angle), y: center.y + radius * sin(angle) * tilt)
            if i == 0 { path.move(to: point) } else { path.addLine(to: point) }
        }
        path.closeSubpath()
        return path
    }
}

/// A flat hexagon for SwiftUI views.
struct HexShape: Shape {
    func path(in rect: CGRect) -> Path {
        Path(HiveLayout.hexPath(center: CGPoint(x: rect.midX, y: rect.midY), radius: rect.width / 2))
    }
}
