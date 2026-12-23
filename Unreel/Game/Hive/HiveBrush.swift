import UIKit

/// A color that can be made lighter or darker, for shading placeholder art.
struct HiveInk {
    var r: CGFloat
    var g: CGFloat
    var b: CGFloat
    var a: CGFloat = 1

    init(_ r: CGFloat, _ g: CGFloat, _ b: CGFloat, _ a: CGFloat = 1) {
        self.r = r
        self.g = g
        self.b = b
        self.a = a
    }

    var ui: UIColor { UIColor(red: r, green: g, blue: b, alpha: a) }

    func lighter(_ t: CGFloat) -> HiveInk { HiveInk(r + (1 - r) * t, g + (1 - g) * t, b + (1 - b) * t, a) }
    /// Shadows lean towards warm brown rather than grey.
    func darker(_ t: CGFloat) -> HiveInk { HiveInk(r + (0.20 - r) * t, g + (0.09 - g) * t, b + (0.05 - b) * t, a) }
    func alpha(_ value: CGFloat) -> HiveInk { HiveInk(r, g, b, value) }

    static let wax = HiveInk(0.98, 0.83, 0.48)
    static let paleWax = HiveInk(1.00, 0.93, 0.74)
    static let honey = HiveInk(0.95, 0.60, 0.10)
    static let nectar = HiveInk(1.00, 0.80, 0.28)
    static let propolis = HiveInk(0.60, 0.36, 0.17)
    static let bark = HiveInk(0.52, 0.35, 0.22)
    static let ink = HiveInk(0.25, 0.15, 0.06)
    static let violet = HiveInk(0.62, 0.46, 0.88)
    static let petal = HiveInk(0.98, 0.72, 0.74)
    static let leaf = HiveInk(0.42, 0.66, 0.30)
}

/// Random numbers that come out the same every time, so the meadow never changes.
struct HiveRandom {
    private var state: UInt64
    init(_ seed: UInt64) { state = seed }

    /// 0..<1
    mutating func unit() -> CGFloat {
        state = state &* 6364136223846793005 &+ 1442695040888963407
        return CGFloat(state >> 40) / CGFloat(1 << 24)
    }
    mutating func between(_ a: CGFloat, _ b: CGFloat) -> CGFloat { a + (b - a) * unit() }
}

/// Draws simple solids seen from 3/4 above into an image. `x` runs right, `y` runs
/// along the ground towards the viewer and `z` runs up; the origin is the middle
/// of the base. Light comes from the upper left.
struct HiveBrush {
    let cg: CGContext

    func at(_ x: CGFloat, _ y: CGFloat, _ z: CGFloat = 0) -> CGPoint {
        CGPoint(x: x, y: y * HiveLayout.tilt - z)
    }

    // MARK: Flat shapes

    func fill(_ path: CGPath, _ color: HiveInk) {
        cg.addPath(path)
        cg.setFillColor(color.ui.cgColor)
        cg.fillPath()
    }

    func stroke(_ path: CGPath, _ color: HiveInk, _ width: CGFloat) {
        cg.addPath(path)
        cg.setStrokeColor(color.ui.cgColor)
        cg.setLineWidth(width)
        cg.setLineJoin(.round)
        cg.setLineCap(.round)
        cg.strokePath()
    }

    /// Fills a path with a color running from top to bottom.
    func shade(_ path: CGPath, _ top: HiveInk, _ bottom: HiveInk) {
        let box = path.boundingBox
        let colors = [top.ui.cgColor, bottom.ui.cgColor] as CFArray
        guard let gradient = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: colors, locations: [0, 1]) else {
            fill(path, top)
            return
        }
        cg.saveGState()
        cg.addPath(path)
        cg.clip()
        cg.drawLinearGradient(gradient, start: CGPoint(x: box.midX, y: box.minY), end: CGPoint(x: box.midX, y: box.maxY), options: [])
        cg.restoreGState()
    }

    /// A soft round spot that fades out at its edge.
    func glow(_ rect: CGRect, _ color: HiveInk) {
        let colors = [color.ui.cgColor, color.alpha(0).ui.cgColor] as CFArray
        guard rect.width > 0, rect.height > 0,
              let gradient = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: colors, locations: [0, 1]) else { return }
        cg.saveGState()
        cg.translateBy(x: rect.midX, y: rect.midY)
        cg.scaleBy(x: rect.width / 2, y: rect.height / 2)
        cg.drawRadialGradient(gradient, startCenter: .zero, startRadius: 0, endCenter: .zero, endRadius: 1, options: [])
        cg.restoreGState()
    }

    func oval(_ center: CGPoint, _ width: CGFloat, _ height: CGFloat) -> CGPath {
        CGPath(ellipseIn: CGRect(x: center.x - width / 2, y: center.y - height / 2, width: width, height: height), transform: nil)
    }

    func polygon(_ points: [CGPoint]) -> CGPath {
        let path = CGMutablePath()
        path.addLines(between: points)
        path.closeSubpath()
        return path
    }

    func line(_ a: CGPoint, _ b: CGPoint, _ color: HiveInk, _ width: CGFloat) {
        let path = CGMutablePath()
        path.move(to: a)
        path.addLine(to: b)
        stroke(path, color, width)
    }

    // MARK: Solids

    /// The six corners of a hexagon lying at height `z`, starting at the right.
    func corners(_ radius: CGFloat, x: CGFloat = 0, y: CGFloat = 0, z: CGFloat) -> [CGPoint] {
        (0..<6).map { i in
            let angle = CGFloat(i) * .pi / 3
            return at(x + radius * cos(angle), y + radius * sin(angle), z)
        }
    }

    /// The six corners of a comb cell (pointy-topped) lying at height `z`: lower right first, then clockwise on screen.
    func cellCorners(_ radius: CGFloat, x: CGFloat = 0, y: CGFloat = 0, z: CGFloat = 0) -> [CGPoint] {
        (0..<6).map { i in
            let angle = (CGFloat(i) * 60 + 30) * .pi / 180
            return at(x + radius * cos(angle), y + radius * sin(angle), z)
        }
    }

    /// The two sides of a comb cell that face the viewer, from its top at `z` down by `depth`.
    func cellSkirt(_ radius: CGFloat, x: CGFloat, y: CGFloat, z: CGFloat, depth: CGFloat, _ color: HiveInk) {
        let top = cellCorners(radius, x: x, y: y, z: z)
        let low = cellCorners(radius, x: x, y: y, z: z - depth)
        fill(polygon([top[0], top[1], low[1], low[0]]), color.darker(0.38))
        fill(polygon([top[1], top[2], low[2], low[1]]), color.darker(0.18))
    }

    /// A hexagonal block with a light top and three visible sides.
    /// `topRadius` makes it taper.
    func prism(_ radius: CGFloat, topRadius: CGFloat? = nil, x: CGFloat = 0, y: CGFloat = 0,
               from z0: CGFloat, to z1: CGFloat, _ color: HiveInk, top: HiveInk? = nil) {
        let low = corners(radius, x: x, y: y, z: z0)
        let high = corners(topRadius ?? radius, x: x, y: y, z: z1)
        let sides = [color.darker(0.42), color.darker(0.22), color.darker(0.06)]
        for i in 0..<3 {
            shade(polygon([high[i], high[i + 1], low[i + 1], low[i]]), sides[i], sides[i].darker(0.18))
        }
        let lid = polygon(high)
        fill(lid, top ?? color.lighter(0.22))
        stroke(lid, color.lighter(0.55).alpha(0.8), 1.5)
        let outline = polygon([high[0], low[0], low[1], low[2], low[3], high[3], high[4], high[5]])
        stroke(outline, color.darker(0.62).alpha(0.7), 1.6)
    }

    /// A six-sided cell set into a flat top: a rim with something in it.
    func cell(_ radius: CGFloat, x: CGFloat, y: CGFloat, z: CGFloat, rim: HiveInk, inside: HiveInk) {
        fill(polygon(corners(radius, x: x, y: y, z: z)), rim)
        let hole = polygon(corners(radius * 0.78, x: x, y: y, z: z))
        shade(hole, inside.darker(0.3), inside)
        stroke(hole, rim.darker(0.4).alpha(0.7), 1)
    }

    /// A standing post or beam between two points.
    func beam(_ a: CGPoint, _ b: CGPoint, _ color: HiveInk, _ width: CGFloat) {
        line(a, b, color.darker(0.55), width + 2)
        line(a, b, color, width)
        line(CGPoint(x: a.x - width * 0.2, y: a.y), CGPoint(x: b.x - width * 0.2, y: b.y), color.lighter(0.35), width * 0.3)
    }
}
