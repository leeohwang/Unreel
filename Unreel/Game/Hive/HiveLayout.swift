import SwiftUI

/// A cell of the honeycomb, in axial coordinates (flat-topped hexagons).
/// `q` counts columns to the right, `r` counts rows downwards.
struct HexSlot: Hashable {
    var q: Int
    var r: Int
}

/// Where each structure sits. This is the only place that knows: to let the
/// player place chambers later, replace `slots` with positions from the saved game.
enum HiveLayout {
    static let slots: [StructureKind: HexSlot] = [
        .queensChamber: HexSlot(q: 0, r: 0),
        .honeyStores: HexSlot(q: 0, r: -1),
        .broodNursery: HexSlot(q: -1, r: 0),
        .ripeningGallery: HexSlot(q: 1, r: -1),
        .waxWorks: HexSlot(q: -1, r: 1),
        .nectarCells: HexSlot(q: 1, r: 0),
    ]
    static let entrance = HexSlot(q: 0, r: 1)

    static func slot(_ kind: StructureKind) -> HexSlot { slots[kind] ?? HexSlot(q: 0, r: 0) }

    /// A flat-topped hexagon. It looks the same whether y points up or down.
    static func hexPath(center: CGPoint = .zero, radius: CGFloat) -> CGPath {
        let path = CGMutablePath()
        for i in 0..<6 {
            let angle = CGFloat(i) * .pi / 3
            let point = CGPoint(x: center.x + radius * cos(angle), y: center.y + radius * sin(angle))
            if i == 0 { path.move(to: point) } else { path.addLine(to: point) }
        }
        path.closeSubpath()
        return path
    }
}

/// Turns comb slots into points for an area of a given size. The SwiftUI buttons
/// and the SpriteKit scene both use it, so they always line up.
struct HiveMetrics: Equatable {
    let size: CGSize
    /// Centre to corner of one hexagon.
    let radius: CGFloat
    private let center: CGPoint

    init(size: CGSize) {
        self.size = size
        radius = max(20, min(size.width / 5.4, size.height / 6.4))
        center = CGPoint(x: size.width / 2, y: size.height * 0.52)
    }

    var cellSize: CGSize { CGSize(width: radius * 2, height: radius * CGFloat(3).squareRoot()) }

    /// In SwiftUI coordinates (y points down).
    func point(_ slot: HexSlot) -> CGPoint {
        CGPoint(x: center.x + radius * 1.5 * CGFloat(slot.q),
                y: center.y + cellSize.height * (CGFloat(slot.r) + CGFloat(slot.q) / 2))
    }

    /// In SpriteKit coordinates (y points up).
    func scenePoint(_ slot: HexSlot) -> CGPoint {
        let p = point(slot)
        return CGPoint(x: p.x, y: size.height - p.y)
    }
}

/// The tappable outline of a cell.
struct HexShape: Shape {
    func path(in rect: CGRect) -> Path {
        Path(HiveLayout.hexPath(center: CGPoint(x: rect.midX, y: rect.midY), radius: rect.width / 2))
    }
}
