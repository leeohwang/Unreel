import UIKit

/// What a bee can carry.
enum BeeLoad: String {
    case nectar, honey, wax
}

/// Placeholder drops of nectar and honey, and flakes of wax.
struct HiveLoadArt {
    let brush: HiveBrush

    func draw(_ load: BeeLoad) {
        if load == .wax {
            let flake = HiveLayout.hexPath(center: CGPoint(x: 8, y: 9), radius: 7)
            brush.shade(flake, .paleWax.lighter(0.4), .wax)
            brush.stroke(flake, .propolis, 1)
            return
        }
        let color: HiveInk = load == .nectar ? .nectar : .honey
        let path = CGMutablePath()
        path.move(to: CGPoint(x: 8, y: 1))
        path.addCurve(to: CGPoint(x: 8, y: 17), control1: CGPoint(x: 9, y: 6), control2: CGPoint(x: 21, y: 16))
        path.addCurve(to: CGPoint(x: 8, y: 1), control1: CGPoint(x: -5, y: 16), control2: CGPoint(x: 7, y: 6))
        path.closeSubpath()
        brush.shade(path, color.lighter(0.35), color)
        brush.stroke(path, color.darker(0.55), 1)
        brush.fill(brush.oval(CGPoint(x: 5.8, y: 11), 2.4, 4), HiveInk(1, 1, 1, 0.8))
    }
}

/// Placeholder meadow plants. The origin is the foot, y points down.
struct HivePlantArt {
    let brush: HiveBrush

    func draw(_ variant: Int) {
        switch variant {
        case 0: flower(petals: 11, .paleWax.lighter(0.7), eye: .nectar, height: 104, reach: 26)
        case 1: flower(petals: 6, HiveInk(0.95, 0.47, 0.38), eye: .ink, height: 88, reach: 28)
        case 2: flower(petals: 8, HiveInk(0.55, 0.58, 0.95), eye: .nectar.lighter(0.4), height: 116, reach: 23)
        case 3: clover()
        case 4: blades([(-20, 40), (-10, 62), (0, 78), (11, 58), (21, 42)])
        case 5: blades([(-14, 26), (-5, 40), (5, 36), (14, 24)])
        case 6: bells()
        default: pebbles()
        }
    }

    /// A bloom season's flower for the comb: slot 1 is a single one, slot 2 a cluster of three.
    func season(_ bloom: Bloom, slot: Int) {
        let color = HiveInk(hex: bloom.color)
        guard slot == 2 else {
            flower(petals: bloom.petalCount, color, eye: bloom.eye, height: 104, reach: 33)
            return
        }
        // The tallest stands behind the other two.
        let stems: [(CGFloat, CGFloat)] = [(0, 112), (-30, 72), (30, 62)]
        for (x, height) in stems {
            brush.cg.saveGState()
            brush.cg.translateBy(x: x, y: 0)
            flower(petals: bloom.petalCount, color, eye: bloom.eye, height: height, reach: 23)
            brush.cg.restoreGState()
        }
    }

    private func stem(to top: CGPoint, bend: CGFloat) {
        let path = CGMutablePath()
        path.move(to: .zero)
        path.addQuadCurve(to: top, control: CGPoint(x: bend, y: top.y * 0.5))
        brush.stroke(path, HiveInk.leaf.darker(0.35), 7)
        brush.stroke(path, .leaf, 4)
    }

    private func leaf(_ foot: CGPoint, _ tip: CGPoint, _ width: CGFloat) {
        let mid = CGPoint(x: (foot.x + tip.x) / 2, y: (foot.y + tip.y) / 2)
        let path = CGMutablePath()
        path.move(to: foot)
        path.addQuadCurve(to: tip, control: CGPoint(x: mid.x, y: mid.y - width))
        path.addQuadCurve(to: foot, control: CGPoint(x: mid.x, y: mid.y + width))
        path.closeSubpath()
        brush.shade(path, .leaf.lighter(0.25), .leaf.darker(0.1))
        brush.stroke(path, HiveInk.leaf.darker(0.4), 1.4)
    }

    private func flower(petals: Int, _ color: HiveInk, eye: HiveInk, height: CGFloat, reach: CGFloat) {
        let top = CGPoint(x: 4, y: -height)
        stem(to: top, bend: -10)
        leaf(CGPoint(x: -3, y: -height * 0.25), CGPoint(x: -36, y: -height * 0.42), 12)
        leaf(CGPoint(x: -3, y: -height * 0.38), CGPoint(x: 32, y: -height * 0.55), 11)
        let cg = brush.cg
        for i in 0..<petals {
            cg.saveGState()
            cg.translateBy(x: top.x, y: top.y)
            // The bloom is tipped towards the viewer, like the ground.
            cg.scaleBy(x: 1, y: 0.8)
            cg.rotate(by: CGFloat(i) / CGFloat(petals) * 2 * .pi)
            let width = min(reach * 0.95, reach * 5 / CGFloat(petals))
            let petal = CGPath(ellipseIn: CGRect(x: -width / 2, y: -reach - 4, width: width, height: reach), transform: nil)
            brush.shade(petal, color.lighter(0.2), color.darker(0.12))
            brush.stroke(petal, color.darker(0.4).alpha(0.6), 1.2)
            cg.restoreGState()
        }
        let middle = brush.oval(top, reach * 0.8, reach * 0.62)
        brush.shade(middle, eye.lighter(0.2), eye.darker(0.2))
        brush.stroke(middle, eye.darker(0.5), 1.2)
    }

    private func clover() {
        for (x, h) in [(-22.0, 34.0), (20.0, 40.0), (0.0, 58.0)] {
            let top = CGPoint(x: CGFloat(x), y: -CGFloat(h))
            stem(to: top, bend: 0)
            for i in 0..<3 {
                let angle = CGFloat(i) * 2 * .pi / 3 - .pi / 2
                let spot = brush.oval(CGPoint(x: top.x + cos(angle) * 11, y: top.y + sin(angle) * 8), 20, 15)
                brush.shade(spot, .leaf.lighter(0.3), .leaf)
                brush.stroke(spot, HiveInk.leaf.darker(0.4), 1.3)
            }
        }
    }

    private func blades(_ list: [(CGFloat, CGFloat)]) {
        for (x, h) in list {
            let path = CGMutablePath()
            path.move(to: CGPoint(x: x * 0.4 - 4, y: 0))
            path.addQuadCurve(to: CGPoint(x: x * 1.5, y: -h), control: CGPoint(x: x * 0.5 - 3, y: -h * 0.6))
            path.addQuadCurve(to: CGPoint(x: x * 0.4 + 4, y: 0), control: CGPoint(x: x * 0.5 + 6, y: -h * 0.5))
            path.closeSubpath()
            brush.shade(path, .leaf.lighter(0.35), .leaf.darker(0.12))
            brush.stroke(path, HiveInk.leaf.darker(0.4).alpha(0.8), 1.2)
        }
    }

    private func bells() {
        let top = CGPoint(x: 16, y: -100)
        stem(to: top, bend: -22)
        leaf(.zero, CGPoint(x: -34, y: -38), 10)
        for (x, y) in [(-16.0, -62.0), (4.0, -80.0), (24.0, -92.0)] {
            let p = CGPoint(x: CGFloat(x), y: CGFloat(y))
            let bell = CGMutablePath()
            bell.move(to: CGPoint(x: p.x, y: p.y - 6))
            bell.addCurve(to: CGPoint(x: p.x - 13, y: p.y + 20), control1: CGPoint(x: p.x - 14, y: p.y - 6), control2: CGPoint(x: p.x - 7, y: p.y + 12))
            bell.addQuadCurve(to: CGPoint(x: p.x + 13, y: p.y + 20), control: CGPoint(x: p.x, y: p.y + 27))
            bell.addCurve(to: CGPoint(x: p.x, y: p.y - 6), control1: CGPoint(x: p.x + 7, y: p.y + 12), control2: CGPoint(x: p.x + 14, y: p.y - 6))
            bell.closeSubpath()
            brush.shade(bell, .violet.darker(0.05), .violet.lighter(0.45))
            brush.stroke(bell, HiveInk.violet.darker(0.4), 1.3)
        }
    }

    private func pebbles() {
        for (x, y, w) in [(-16.0, -9.0, 34.0), (15.0, -7.0, 26.0), (2.0, -4.0, 18.0)] {
            let stone = brush.oval(CGPoint(x: CGFloat(x), y: CGFloat(y)), CGFloat(w), CGFloat(w) * 0.6)
            brush.shade(stone, HiveInk(0.86, 0.83, 0.76), HiveInk(0.62, 0.57, 0.50))
            brush.stroke(stone, HiveInk(0.40, 0.34, 0.28), 1.3)
        }
    }
}
