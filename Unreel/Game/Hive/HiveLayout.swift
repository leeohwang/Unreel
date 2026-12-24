import Foundation
#if canImport(CoreGraphics)
import CoreGraphics
#endif

/// Where cells of the comb are in the hive's world. This is the only place that knows.
///
/// World points have their origin in the middle of the comb, with y pointing up.
/// Cells are pointy-topped hexagons in rows. The ground is seen from about 3/4
/// above: distances into the picture are shortened by `tilt`, heights are drawn
/// straight up. (What stands where is in HiveMap.swift.)
enum HiveLayout {
    static let tilt: CGFloat = 0.62
    /// From one cell to the next in a row.
    static let cellWidth: CGFloat = 72
    /// Centre to corner of a cell, before the tilt.
    static let cellRadius: CGFloat = cellWidth / 1.7320508
    /// From one row to the next along the ground, before the tilt.
    static let rowStep: CGFloat = cellRadius * 1.5

    /// The meadow around the comb is wide, because a landscape screen that shows the
    /// whole height of the comb also shows a lot of ground on both sides of it.
    static let worldSize = CGSize(width: 3200, height: 2200)
    static var worldRect: CGRect {
        CGRect(x: -worldSize.width / 2, y: -worldSize.height / 2, width: worldSize.width, height: worldSize.height)
    }
    /// The comb itself.
    static var combRect: CGRect {
        let halfWidth = cellWidth * (CGFloat(Balance.combRadius) + 0.5)
        let halfHeight = (rowStep * CGFloat(Balance.combRadius) + cellRadius) * tilt
        return CGRect(x: -halfWidth, y: -halfHeight, width: halfWidth * 2, height: halfHeight * 2)
    }

    /// How many cells fit along the shorter side of the screen (its height, in landscape):
    /// at the usual zoom, as far out and as close as it goes.
    static let cellsAcrossAtHome: CGFloat = 6.6
    /// Home backs away up to here for a nearby chamber, and up to the next for one to collect from.
    static let cellsAcrossAtHomeOthers: CGFloat = 7.5
    static let cellsAcrossAtHomeMost: CGFloat = 10
    static let cellsAcrossFar: CGFloat = 15
    static let cellsAcrossNear: CGFloat = 3.4

    // MARK: Cells and points

    /// The middle of a cell in the world.
    static func point(_ hex: Hex) -> CGPoint {
        CGPoint(x: cellWidth * (CGFloat(hex.q) + CGFloat(hex.r) / 2), y: -rowStep * tilt * CGFloat(hex.r))
    }

    /// The cell under a point of the world (which may lie outside the comb).
    static func hex(at p: CGPoint) -> Hex {
        let (q, r) = fraction(p)
        return rounded(q, r)
    }

    /// Steps from the middle to a point, in cells.
    static func ring(of p: CGPoint) -> CGFloat {
        let (q, r) = fraction(p)
        return max(abs(q), abs(r), abs(q + r))
    }

    private static func fraction(_ p: CGPoint) -> (CGFloat, CGFloat) {
        let r = -p.y / (rowStep * tilt)
        return (p.x / cellWidth - r / 2, r)
    }

    private static func rounded(_ q: CGFloat, _ r: CGFloat) -> Hex {
        let s = -q - r
        var a = q.rounded(), b = r.rounded()
        let c = s.rounded()
        let da = abs(a - q), db = abs(b - r), dc = abs(c - s)
        if da > db && da > dc { a = -b - c } else if db > dc { b = -a - c }
        return Hex(Int(a), Int(b))
    }

    /// The nearest cell that is on the comb.
    static func onComb(_ hex: Hex) -> Hex {
        let far = hex.distance(to: .zero)
        guard far > Balance.combRadius else { return hex }
        let t = CGFloat(Balance.combRadius) / CGFloat(far)
        var near = rounded(CGFloat(hex.q) * t, CGFloat(hex.r) * t)
        while near.distance(to: .zero) > Balance.combRadius {
            guard let step = Hex.neighbors.map({ near + $0 }).min(by: { $0.distance(to: .zero) < $1.distance(to: .zero) }) else { break }
            near = step
        }
        return near
    }

    // MARK: Structures

    /// The middle of a footprint, measured from its anchor cell.
    static func middle(of kind: StructureKind) -> CGPoint {
        let points = Balance.footprint(kind).map { point($0) }
        let n = CGFloat(max(points.count, 1))
        return CGPoint(x: points.reduce(0) { $0 + $1.x } / n, y: points.reduce(0) { $0 + $1.y } / n)
    }

    /// Where a structure's picture stands: the middle of the cells it covers.
    static func point(_ kind: StructureKind, at hex: Hex) -> CGPoint {
        let p = point(hex), m = middle(of: kind)
        return CGPoint(x: p.x + m.x, y: p.y + m.y)
    }

    /// The anchor cell that puts the middle of a structure closest to `p`.
    static func anchor(_ kind: StructureKind, centeredAt p: CGPoint) -> Hex {
        let m = middle(of: kind)
        return hex(at: CGPoint(x: p.x - m.x, y: p.y - m.y))
    }

    /// From the middle of a structure to its left or right edge.
    static func halfWidth(_ kind: StructureKind) -> CGFloat {
        let m = middle(of: kind)
        return (Balance.footprint(kind).map { abs(point($0).x - m.x) }.max() ?? 0) + cellWidth / 2
    }

    /// From the middle of a structure to its nearest edge, towards the viewer.
    static func front(_ kind: StructureKind) -> CGFloat {
        let m = middle(of: kind)
        return (Balance.footprint(kind).map { m.y - point($0).y }.max() ?? 0) + cellRadius * tilt
    }

    /// The placeholder pictures are all drawn for the largest footprint and made smaller for the others.
    static func artScale(_ kind: StructureKind) -> CGFloat {
        switch Balance.footprint(kind).count {
        case 7: return 1
        case 4: return 0.74
        case 3: return 0.64
        default: return 0.36
        }
    }

    /// The Queen's Chamber is drawn larger than its cells: it is the heart of the hive and
    /// the first thing the eye should land on.
    static func emphasis(_ kind: StructureKind) -> CGFloat { kind == .queensChamber ? 1.16 : 1 }

    /// Things lower on the screen are nearer, so they draw in front.
    static func depth(_ y: CGFloat) -> CGFloat { (worldSize.height / 2 - y) * 0.1 }
}
