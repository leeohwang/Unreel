import UIKit

/// Placeholder pictures of everything that stands on the comb, and of the gate, for names that
/// have no picture in the asset catalog.
///
/// The origin is the middle of the cells the structure covers. The slab under it is
/// drawn at world size. The buildings themselves are drawn as if they stood on the
/// largest footprint (about 220 points wide, with the slab's top at z = 13) and are
/// scaled down by `HiveLayout.artScale` for the smaller ones.
struct HiveStructureArt {
    let brush: HiveBrush

    /// The level 1 to 5 picture of a chamber.
    func draw(_ kind: StructureKind, level: Int) {
        let level = min(max(level, 1), 5)
        slab(kind)
        scaled(kind) {
            switch kind {
            case .queensChamber: queensChamber(level)
            case .broodNursery: broodNursery(level)
            case .nectarCells: nectarCells(level)
            case .ripeningGallery: ripeningGallery(level)
            case .honeyStores: honeyStores(level)
            case .waxWorks: waxWorks(level)
            case .pollenPantry: pollenPantry(level)
            case .guardPost: guardPost(level)
            // These have pictures of their own: `wall(joins:)` and `decoration(_:)`.
            case .wall, .decoration: break
            }
        }
    }

    private func scaled(_ kind: StructureKind, _ body: () -> Void) {
        let k = HiveLayout.artScale(kind)
        brush.cg.saveGState()
        brush.cg.scaleBy(x: k, y: k)
        body()
        brush.cg.restoreGState()
    }

    /// How far a structure rises above the middle of its base, in world points: measured from the
    /// pictures by art/buildings/install.py.
    static func height(_ kind: StructureKind, level: Int) -> CGFloat {
        if kind == .wall { return 34 }
        if kind == .decoration { return 70 }
        guard level > 0 else { return 30 }
        let tall: [CGFloat]
        switch kind {
        case .queensChamber: tall = [146, 149, 156, 204, 229]
        case .broodNursery: tall = [89, 94, 116, 128, 168]
        case .nectarCells: tall = [83, 100, 101, 128, 176]
        case .ripeningGallery: tall = [72, 114, 119, 139, 170]
        case .honeyStores: tall = [72, 72, 107, 130, 163]
        case .waxWorks: tall = [100, 105, 110, 139, 162]
        case .pollenPantry: tall = [114, 118, 130, 152, 183]
        case .guardPost: tall = [106, 117, 130, 142, 166]
        case .wall, .decoration: return 34
        }
        return tall[min(level, 5) - 1]
    }

    /// The height of a Guard Post's platform, where a guard stands (before scaling).
    static func lookout(level: Int) -> CGFloat { 62 + CGFloat(min(max(level, 1), 5)) * 15 }

    // MARK: The slab under a structure

    /// A low plate in the shape of the cells the structure covers. Its top is pale wax, well
    /// lighter than the floor, so that each chamber stands out on a plot of its own.
    private func slab(_ kind: StructureKind, top: HiveInk = HiveInk(0.95, 0.83, 0.60)) {
        let height = 13 * HiveLayout.artScale(kind)
        let cells = slabCells(kind)
        let radius = HiveLayout.cellRadius - 2
        for cell in cells { brush.cellSkirt(radius, x: cell.x, y: cell.y, z: height, depth: height, .propolis) }
        for cell in cells {
            let tile = brush.polygon(brush.cellCorners(radius + 1.6, x: cell.x, y: cell.y, z: height))
            brush.fill(tile, top)
            brush.stroke(tile, top.lighter(0.4).alpha(0.7), 1.4)
        }
    }

    /// The middles of the covered cells on the ground (y towards the viewer), back to front.
    private func slabCells(_ kind: StructureKind) -> [(x: CGFloat, y: CGFloat)] {
        let middle = HiveLayout.middle(of: kind)
        return Balance.footprint(kind).map { cell -> (x: CGFloat, y: CGFloat) in
            let p = HiveLayout.point(cell)
            return (p.x - middle.x, (middle.y - p.y) / HiveLayout.tilt)
        }.sorted { $0.y < $1.y }
    }

    // MARK: Queen's Chamber: a tiered wax mound that opens into a crocus bloom

    private func queensChamber(_ level: Int) {
        let wax = HiveInk(1.00, 0.86, 0.56)
        let tiers = level + 1
        var z: CGFloat = 13
        // Queen cells, shaped like acorns of wax, grow at the sides from level 3.
        if level >= 3 {
            for side in [CGFloat(-1), CGFloat(1)] {
                queenCell(x: side * 80, y: 14, z: 13, height: 44 + CGFloat(level) * 6)
            }
        }
        for i in 0..<tiers {
            let radius = 74 - CGFloat(i) * 9
            brush.prism(radius, topRadius: radius - 5, y: 0, from: z, to: z + 24, wax, top: .violet.lighter(0.45))
            // A row of small lit windows on each tier's front.
            if i > 0 {
                for x in [CGFloat(-0.26), 0, 0.26] {
                    let spot = brush.at(x * radius, radius * 0.86, z + 12)
                    brush.fill(HiveLayout.hexPath(center: spot, radius: 4.5), .violet.darker(0.35))
                    brush.fill(HiveLayout.hexPath(center: spot, radius: 2.8), .nectar)
                }
            }
            z += 24
        }
        // The door.
        archDoor(y: 64, z: 13, width: 28, height: 26)

        let tip = 74 - CGFloat(tiers) * 9
        // The bloom: outer petals lean out, the middle one stands in front.
        let size = max(20, tip * 0.62)
        let foot = brush.at(0, 0, z)
        for lean in [CGFloat(-0.95), 0.95, -0.5, 0.5, 0] {
            crocusPetal(foot, lean: lean, width: size, height: 40 - abs(lean) * 6)
        }
    }

    private func crocusPetal(_ foot: CGPoint, lean: CGFloat, width: CGFloat, height: CGFloat) {
        brush.cg.saveGState()
        brush.cg.translateBy(x: foot.x + lean * width * 0.4, y: foot.y)
        brush.cg.rotate(by: lean * 0.75)
        let path = CGMutablePath()
        path.move(to: CGPoint(x: 0, y: 5))
        path.addCurve(to: CGPoint(x: 0, y: -height), control1: CGPoint(x: -width * 0.8, y: -height * 0.2), control2: CGPoint(x: -width * 0.45, y: -height * 0.8))
        path.addCurve(to: CGPoint(x: 0, y: 5), control1: CGPoint(x: width * 0.45, y: -height * 0.8), control2: CGPoint(x: width * 0.8, y: -height * 0.2))
        path.closeSubpath()
        brush.shade(path, .violet.lighter(0.5), .violet)
        brush.stroke(path, HiveInk.violet.darker(0.4), 1.4)
        brush.line(CGPoint(x: 0, y: -2), CGPoint(x: 0, y: -height * 0.65), HiveInk.violet.darker(0.15).alpha(0.5), 1.5)
        brush.cg.restoreGState()
    }

    private func queenCell(x: CGFloat, y: CGFloat, z: CGFloat, height: CGFloat) {
        let foot = brush.at(x, y, z)
        let body = CGMutablePath()
        body.move(to: CGPoint(x: foot.x - 15, y: foot.y + 4))
        body.addCurve(to: CGPoint(x: foot.x, y: foot.y - height), control1: CGPoint(x: foot.x - 27, y: foot.y - height * 0.5), control2: CGPoint(x: foot.x - 13, y: foot.y - height))
        body.addCurve(to: CGPoint(x: foot.x + 15, y: foot.y + 4), control1: CGPoint(x: foot.x + 13, y: foot.y - height), control2: CGPoint(x: foot.x + 27, y: foot.y - height * 0.5))
        body.addQuadCurve(to: CGPoint(x: foot.x - 15, y: foot.y + 4), control: CGPoint(x: foot.x, y: foot.y + 11))
        body.closeSubpath()
        brush.shade(body, HiveInk(1.00, 0.86, 0.56), HiveInk(0.80, 0.52, 0.24))
        brush.cg.saveGState()
        brush.cg.addPath(body)
        brush.cg.clip()
        for column in -3...3 {
            for row in 0...7 {
                let up = CGFloat(row) * 12 + (column % 2 == 0 ? 0 : 6)
                brush.stroke(HiveLayout.hexPath(center: CGPoint(x: foot.x + CGFloat(column) * 10.5, y: foot.y - up), radius: 7), .propolis.alpha(0.35), 1.3)
            }
        }
        brush.cg.restoreGState()
        brush.stroke(body, HiveInk.propolis.darker(0.2), 1.6)
    }

    private func archDoor(y: CGFloat, z: CGFloat, width: CGFloat, height: CGFloat) {
        let foot = brush.at(0, y, z)
        let outer = arch(foot, width + 8, height + 5)
        brush.fill(outer, .honey.lighter(0.25))
        brush.stroke(outer, .propolis.darker(0.3), 1.4)
        brush.shade(arch(foot, width, height), HiveInk(0.28, 0.15, 0.08), HiveInk(0.55, 0.30, 0.10))
    }

    private func arch(_ foot: CGPoint, _ width: CGFloat, _ height: CGFloat) -> CGPath {
        let path = CGMutablePath()
        path.move(to: CGPoint(x: foot.x - width / 2, y: foot.y))
        path.addLine(to: CGPoint(x: foot.x - width / 2, y: foot.y - height * 0.5))
        path.addQuadCurve(to: CGPoint(x: foot.x, y: foot.y - height), control: CGPoint(x: foot.x - width / 2, y: foot.y - height))
        path.addQuadCurve(to: CGPoint(x: foot.x + width / 2, y: foot.y - height * 0.5), control: CGPoint(x: foot.x + width / 2, y: foot.y - height))
        path.addLine(to: CGPoint(x: foot.x + width / 2, y: foot.y))
        path.closeSubpath()
        return path
    }

    // MARK: Brood Nursery: a cradle of petals around a slab of capped cells

    private func broodNursery(_ level: Int) {
        let petals = level + 3
        for i in 0..<petals {
            let t = petals == 1 ? 0.5 : CGFloat(i) / CGFloat(petals - 1)
            // Outer petals first, so the middle ones overlap them.
            petal(lean: (t - 0.5) * 1.75, length: 74 + CGFloat(level) * 9)
        }
        let top = 24 + CGFloat(level) * 4
        brush.prism(88, topRadius: 84, y: 6, from: 13, to: top, HiveInk(0.93, 0.74, 0.50))

        // Nineteen cells on top. More of them are capped at each level.
        let capped = [5, 9, 13, 16, 19][level - 1]
        var spots: [(x: CGFloat, y: CGFloat, order: CGFloat)] = []
        for q in -2...2 {
            for r in -2...2 where abs(q + r) <= 2 {
                let x = 16.5 * 1.5 * CGFloat(q)
                let y = 16.5 * 1.732 * (CGFloat(r) + CGFloat(q) / 2)
                spots.append((x, y + 6, hypot(x, y)))
            }
        }
        spots.sort { $0.order < $1.order }
        for (i, spot) in spots.enumerated() {
            brush.cell(16, x: spot.x, y: spot.y, z: top, rim: .wax, inside: HiveInk(0.72, 0.46, 0.22))
            let middle = brush.at(spot.x, spot.y, top)
            if i < capped {
                let dome = brush.oval(CGPoint(x: middle.x, y: middle.y - 2.5), 22, 15)
                brush.shade(dome, .paleWax.lighter(0.3), HiveInk(0.90, 0.70, 0.46))
                brush.stroke(dome, .propolis.alpha(0.6), 1)
            } else {
                // A curled-up little one.
                brush.stroke(brush.oval(CGPoint(x: middle.x, y: middle.y), 8, 5), HiveInk(1, 0.98, 0.92), 3.5)
            }
        }
        archDoor(y: 82, z: 13, width: 24, height: 17)
    }

    private func petal(lean: CGFloat, length: CGFloat) {
        let foot = brush.at(sin(lean) * 62, -46, 13)
        brush.cg.saveGState()
        brush.cg.translateBy(x: foot.x, y: foot.y)
        brush.cg.rotate(by: lean * 0.62)
        let path = CGMutablePath()
        path.move(to: CGPoint(x: -12, y: 8))
        path.addCurve(to: CGPoint(x: 0, y: -length), control1: CGPoint(x: -44, y: -length * 0.45), control2: CGPoint(x: -26, y: -length * 0.95))
        path.addCurve(to: CGPoint(x: 12, y: 8), control1: CGPoint(x: 26, y: -length * 0.95), control2: CGPoint(x: 44, y: -length * 0.45))
        path.closeSubpath()
        brush.shade(path, .petal.lighter(0.55), .petal)
        brush.stroke(path, .petal.darker(0.4).alpha(0.7), 1.5)
        brush.line(CGPoint(x: 0, y: -4), CGPoint(x: 0, y: -length * 0.7), .petal.darker(0.12).alpha(0.6), 2)
        brush.cg.restoreGState()
    }

    // MARK: Nectar Cells: tall open wells full of nectar

    private func nectarCells(_ level: Int) {
        // Back to front, so nearer wells overlap the ones behind.
        let wells: [(x: CGFloat, y: CGFloat, rise: CGFloat, from: Int)] = [
            (0, -56, 26, 4), (-49, -28, 14, 3), (49, -28, 20, 2),
            (0, 0, 10, 1), (-49, 28, 4, 1), (49, 28, -2, 5), (0, 56, -8, 1),
        ]
        let base = 30 + CGFloat(level) * 7
        for well in wells where level >= well.from {
            let top = base + well.rise
            brush.prism(32, topRadius: 31, x: well.x, y: well.y, from: 13, to: top, .wax)
            let rim = brush.corners(25, x: well.x, y: well.y, z: top)
            brush.fill(brush.polygon(rim), HiveInk.honey.darker(0.45))
            let pool = brush.polygon(brush.corners(23, x: well.x, y: well.y, z: top - 3))
            brush.shade(pool, .honey, .nectar)
            let middle = brush.at(well.x, well.y, top - 3)
            brush.fill(brush.oval(CGPoint(x: middle.x - 7, y: middle.y - 4), 15, 5), HiveInk(1, 0.98, 0.85, 0.9))
            brush.fill(brush.oval(CGPoint(x: middle.x + 8, y: middle.y + 4), 5, 3), HiveInk(1, 0.98, 0.85, 0.7))
            // A drip down the front.
            let lip = brush.at(well.x - 8, well.y + 26, top)
            brush.line(lip, CGPoint(x: lip.x, y: lip.y + 11), .nectar, 5)
        }
    }

    // MARK: Ripening Gallery: upright comb sheets over a fanning ledge

    private func ripeningGallery(_ level: Int) {
        let sheets = 1 + (level + 1) / 2
        for i in 0..<sheets {
            let back = CGFloat(sheets - 1 - i)
            sheet(y: 14 - back * 30, width: 134 - back * 10, height: 50 + CGFloat(level) * 11 + back * 6)
        }
        // The ledge where bees stand and fan.
        brush.prism(56, topRadius: 58, x: 0, y: 52, from: 13, to: 25, HiveInk(0.90, 0.66, 0.30))
        for x in [CGFloat(-30), 0, 30] {
            brush.line(brush.at(x, 26, 25), brush.at(x, 90, 25), .propolis.alpha(0.35), 1.5)
        }
        // Little leaf fans at both ends.
        for side in [CGFloat(-1), CGFloat(1)] {
            for lift in 0..<min(level, 3) {
                let foot = brush.at(side * 76, 20, 13)
                brush.cg.saveGState()
                brush.cg.translateBy(x: foot.x, y: foot.y)
                brush.cg.rotate(by: side * (0.25 + CGFloat(lift) * 0.42))
                let leaf = CGMutablePath()
                leaf.move(to: .zero)
                leaf.addQuadCurve(to: CGPoint(x: 0, y: -46), control: CGPoint(x: -17, y: -24))
                leaf.addQuadCurve(to: .zero, control: CGPoint(x: 17, y: -24))
                leaf.closeSubpath()
                brush.shade(leaf, .leaf.lighter(0.3), .leaf)
                brush.stroke(leaf, .leaf.darker(0.45), 1.3)
                brush.cg.restoreGState()
            }
        }
    }

    private func sheet(y: CGFloat, width: CGFloat, height: CGFloat) {
        let foot = brush.at(0, y, 13)
        let w = width / 2
        func outline(_ shift: CGFloat) -> CGPath {
            let path = CGMutablePath()
            path.move(to: CGPoint(x: foot.x - w, y: foot.y))
            path.addLine(to: CGPoint(x: foot.x - w, y: foot.y - height * 0.7 - shift))
            path.addQuadCurve(to: CGPoint(x: foot.x + w, y: foot.y - height * 0.7 - shift), control: CGPoint(x: foot.x, y: foot.y - height * 1.3 - shift))
            path.addLine(to: CGPoint(x: foot.x + w, y: foot.y))
            path.closeSubpath()
            return path
        }
        brush.fill(outline(7), HiveInk.wax.lighter(0.4))
        brush.stroke(outline(7), .propolis.darker(0.2), 1.6)
        let face = outline(0)
        brush.shade(face, .nectar.darker(0.05), .honey.darker(0.12))
        brush.cg.saveGState()
        brush.cg.addPath(face)
        brush.cg.clip()
        for column in -6...6 {
            for row in 0...11 {
                let x = foot.x + CGFloat(column) * 12.5
                let up = CGFloat(row) * 14.4 + (column % 2 == 0 ? 0 : 7.2)
                brush.stroke(HiveLayout.hexPath(center: CGPoint(x: x, y: foot.y - up), radius: 8.3), .paleWax.alpha(0.75), 1.6)
            }
        }
        brush.cg.restoreGState()
        brush.stroke(face, .propolis.darker(0.2), 1.6)
    }

    // MARK: Honey Stores: a stack of sealed honey pots

    private func honeyStores(_ level: Int) {
        // Back to front and bottom to top.
        let pots: [(x: CGFloat, y: CGFloat, z: CGFloat, size: CGFloat, from: Int)] = [
            (-34, -34, 13, 1.0, 1), (34, -34, 13, 1.0, 3),
            (0, -30, 53, 0.95, 4),
            (-56, 18, 13, 1.0, 2), (56, 18, 13, 1.0, 1), (0, 22, 13, 1.1, 1),
            (-30, 16, 54, 0.9, 2), (30, 16, 54, 0.9, 4),
            (0, 12, 90, 0.9, 5),
        ]
        for pot in pots where level >= pot.from {
            honeyPot(x: pot.x, y: pot.y + 16, z: pot.z, size: pot.size)
        }
    }

    private func honeyPot(x: CGFloat, y: CGFloat, z: CGFloat, size: CGFloat) {
        let foot = brush.at(x, y, z)
        let w = 58 * size, h = 45 * size
        let body = CGMutablePath()
        body.move(to: CGPoint(x: foot.x - w * 0.3, y: foot.y + 7))
        body.addCurve(to: CGPoint(x: foot.x - w * 0.3, y: foot.y - h), control1: CGPoint(x: foot.x - w * 0.62, y: foot.y - 2), control2: CGPoint(x: foot.x - w * 0.6, y: foot.y - h * 0.9))
        body.addLine(to: CGPoint(x: foot.x + w * 0.3, y: foot.y - h))
        body.addCurve(to: CGPoint(x: foot.x + w * 0.3, y: foot.y + 7), control1: CGPoint(x: foot.x + w * 0.6, y: foot.y - h * 0.9), control2: CGPoint(x: foot.x + w * 0.62, y: foot.y - 2))
        body.addQuadCurve(to: CGPoint(x: foot.x - w * 0.3, y: foot.y + 7), control: CGPoint(x: foot.x, y: foot.y + 15))
        body.closeSubpath()
        brush.shade(body, .honey.lighter(0.12), .honey.darker(0.38))
        brush.stroke(body, .honey.darker(0.7), 1.6)
        brush.fill(brush.oval(CGPoint(x: foot.x - w * 0.27, y: foot.y - h * 0.5), w * 0.13, h * 0.4), HiveInk(1, 0.93, 0.7, 0.75))
        // The wax seal, with a run of honey under it.
        let run = CGPoint(x: foot.x + w * 0.12, y: foot.y - h * 0.88)
        brush.line(run, CGPoint(x: run.x, y: run.y + h * 0.35), .nectar, 6 * size)
        let lid = brush.oval(CGPoint(x: foot.x, y: foot.y - h), w * 0.8, w * 0.36)
        brush.shade(lid, .paleWax.lighter(0.3), .paleWax.darker(0.12))
        brush.stroke(lid, .propolis.darker(0.2), 1.5)
        brush.stroke(HiveLayout.hexPath(center: CGPoint(x: foot.x, y: foot.y - h), radius: w * 0.17, tilt: 0.5), .propolis.alpha(0.6), 1.5)
    }

    // MARK: Wax Works: a builders' yard with a frame, a hoist and wax blocks

    private func waxWorks(_ level: Int) {
        let top = 58 + CGFloat(level) * 15
        let wood = HiveInk.bark.lighter(0.15)
        let posts: [(CGFloat, CGFloat)] = [(-58, -40), (58, -40), (-66, 34), (66, 34)]
        // The back of the frame.
        for post in posts.prefix(2) { brush.beam(brush.at(post.0, post.1, 13), brush.at(post.0, post.1, top), wood, 7) }
        brush.beam(brush.at(-62, -40, top), brush.at(62, -40, top), wood, 7)
        if level >= 2 { brush.beam(brush.at(-58, -40, 20), brush.at(58, -40, top - 6), wood.darker(0.1), 4) }
        if level >= 4 { brush.beam(brush.at(58, -40, 20), brush.at(-58, -40, top - 6), wood.darker(0.1), 4) }

        // Wax blocks, more at each level.
        let blocks: [(x: CGFloat, y: CGFloat, z: CGFloat)] = [
            (-26, -18, 13), (26, -18, 13), (0, 8, 13), (-26, -18, 35), (26, -18, 35), (0, 6, 35), (0, -14, 57),
        ]
        for block in blocks.prefix(2 + level) {
            brush.prism(26, topRadius: 24, x: block.x, y: block.y, from: block.z, to: block.z + 22, .wax)
        }

        // The front of the frame, with a slanting roof of wax sheets.
        for post in posts.suffix(2) { brush.beam(brush.at(post.0, post.1, 13), brush.at(post.0, post.1, top - 8), wood, 8) }
        for side in [CGFloat(-1), CGFloat(1)] {
            let roof = brush.polygon([
                brush.at(side * 8, -40, top + 22), brush.at(side * 72, -40, top - 2),
                brush.at(side * 80, 34, top - 12), brush.at(side * 8, 34, top + 12),
            ])
            brush.shade(roof, side < 0 ? .paleWax : .paleWax.darker(0.12), side < 0 ? .wax : HiveInk.wax.darker(0.15))
            brush.stroke(roof, .propolis.darker(0.2), 1.8)
        }
        // The hoist, with a flake of fresh wax.
        let hook = brush.at(0, 44, top - 4)
        brush.line(hook, CGPoint(x: hook.x, y: hook.y + 22), .bark.darker(0.4), 2)
        let flake = HiveLayout.hexPath(center: CGPoint(x: hook.x, y: hook.y + 31), radius: 11)
        brush.shade(flake, .paleWax.lighter(0.4), .wax)
        brush.stroke(flake, .propolis, 1.5)
    }

    // MARK: Pollen Pantry: baskets heaped with pollen of every color

    private func pollenPantry(_ level: Int) {
        let colors = [HiveInk(1.00, 0.80, 0.22), HiveInk(0.97, 0.58, 0.20), HiveInk(0.93, 0.46, 0.44),
                      HiveInk(0.74, 0.60, 0.92), HiveInk(0.72, 0.84, 0.42), HiveInk(1.00, 0.92, 0.62)]
        // Back to front and bottom to top.
        let baskets: [(x: CGFloat, y: CGFloat, z: CGFloat, from: Int)] = [
            (-46, -34, 13, 1), (46, -34, 13, 1), (0, -40, 13, 2),
            (-24, -36, 49, 3), (24, -36, 49, 4), (0, -36, 85, 5),
            (0, 26, 13, 1), (-42, 14, 13, 4), (42, 14, 13, 3),
        ]
        for (i, basket) in baskets.enumerated() where level >= basket.from {
            pollenBasket(x: basket.x, y: basket.y, z: basket.z, color: colors[i % colors.count])
        }
    }

    private func pollenBasket(x: CGFloat, y: CGFloat, z: CGFloat, color: HiveInk) {
        brush.prism(26, topRadius: 33, x: x, y: y, from: z, to: z + 28, HiveInk(0.80, 0.58, 0.32), top: HiveInk(0.52, 0.34, 0.18))
        // Woven bands on the two front sides.
        for up in [CGFloat(9), 18] {
            let r = 26 + 7 * up / 28
            let band = brush.corners(r, x: x, y: y, z: z + up)
            let path = CGMutablePath()
            path.addLines(between: [band[0], band[1], band[2], band[3]])
            brush.stroke(path, HiveInk.bark.darker(0.2).alpha(0.6), 2)
        }
        let middle = brush.at(x, y, z + 28)
        let heap = CGMutablePath()
        heap.move(to: CGPoint(x: middle.x - 27, y: middle.y))
        heap.addQuadCurve(to: CGPoint(x: middle.x + 27, y: middle.y), control: CGPoint(x: middle.x, y: middle.y - 44))
        heap.addQuadCurve(to: CGPoint(x: middle.x - 27, y: middle.y), control: CGPoint(x: middle.x, y: middle.y + 26))
        heap.closeSubpath()
        brush.shade(heap, color.lighter(0.3), color.darker(0.12))
        brush.stroke(heap, color.darker(0.45), 1.6)
        for (dx, dy) in [(-13.0, -3.0), (-2.0, -13.0), (9.0, -5.0), (1.0, 3.0), (17.0, 1.0), (-8.0, 5.0)] {
            let grain = brush.oval(CGPoint(x: middle.x + CGFloat(dx), y: middle.y + CGFloat(dy)), 8, 7)
            brush.fill(grain, color.lighter(0.45))
            brush.stroke(grain, color.darker(0.3).alpha(0.7), 1)
        }
    }

    // MARK: Guard Post: a raised wax lookout with a petal for a flag

    private func guardPost(_ level: Int) {
        let platform = HiveStructureArt.lookout(level: level)
        let wax = HiveInk(0.97, 0.78, 0.42)
        brush.prism(66, topRadius: 48, from: 13, to: 34, .propolis.lighter(0.12))
        // Propolis buttresses from level 3.
        if level >= 3 {
            for side in [CGFloat(-1), CGFloat(1)] {
                brush.prism(20, topRadius: 9, x: side * 56, y: 8, from: 13, to: 58 + CGFloat(level) * 5, .propolis)
            }
        }
        brush.prism(38, topRadius: 28, from: 34, to: platform - 10, wax)
        // Slits to look out of, one more for each level.
        for i in 0..<level {
            let up = 46 + CGFloat(i) * (platform - 66) / CGFloat(max(level, 1))
            let spot = brush.at(i % 2 == 0 ? -7 : 8, 30, up)
            brush.fill(brush.oval(spot, 6, 10), HiveInk(0.30, 0.17, 0.08))
        }
        // The platform, open at the front, with a rim of little teeth.
        brush.prism(44, topRadius: 50, from: platform - 10, to: platform, wax, top: HiveInk(0.88, 0.66, 0.34))
        for (i, corner) in brush.corners(46, z: platform).enumerated() where i != 1 && i != 2 {
            brush.fill(HiveLayout.hexPath(center: CGPoint(x: corner.x, y: corner.y - 4), radius: 7), wax.lighter(0.3))
            brush.stroke(HiveLayout.hexPath(center: CGPoint(x: corner.x, y: corner.y - 4), radius: 7), .propolis, 1.5)
        }
        // A petal on a stalk.
        let foot = brush.at(-30, -20, platform)
        let tip = CGPoint(x: foot.x, y: foot.y - 46)
        brush.beam(foot, tip, .leaf, 4)
        let flag = CGMutablePath()
        flag.move(to: CGPoint(x: tip.x, y: tip.y))
        flag.addQuadCurve(to: CGPoint(x: tip.x + 34, y: tip.y + 13), control: CGPoint(x: tip.x + 20, y: tip.y - 8))
        flag.addQuadCurve(to: CGPoint(x: tip.x, y: tip.y + 20), control: CGPoint(x: tip.x + 18, y: tip.y + 25))
        flag.closeSubpath()
        brush.shade(flag, HiveInk(1.00, 0.58, 0.50), HiveInk(0.90, 0.34, 0.36))
        brush.stroke(flag, HiveInk(0.50, 0.14, 0.16), 1.6)
    }

    // MARK: Propolis Wall

    /// One piece of a ridge. Bit `i` of `joins` is set when the cell in direction
    /// `Hex.neighbors[i]` also has a wall, and the ridge then runs up to its edge.
    func wall(joins: Int) {
        let arms = Hex.neighbors.enumerated().filter { joins & (1 << $0.offset) != 0 }.map { item -> CGPoint in
            let p = HiveLayout.point(item.element)
            // A little past the edge, so two pieces leave no gap.
            return CGPoint(x: p.x * 0.53, y: -p.y * 0.53)
        }
        let height: CGFloat = 17
        brush.fill(brush.oval(CGPoint(x: 2, y: 4), 48, 28), HiveInk(0.18, 0.10, 0.04, 0.35))
        for arm in arms where arm.y < -1 { ridge(to: arm, height: height) }
        let knob = HiveInk(0.66, 0.37, 0.13)
        brush.prism(19, topRadius: 15, from: 0, to: height + 5, knob, top: knob.lighter(0.3))
        brush.fill(brush.oval(CGPoint(x: -4, y: -height - 7), 11, 4), HiveInk(1, 0.86, 0.55, 0.75))
        for arm in arms where arm.y >= -1 { ridge(to: arm, height: height) }
    }

    private func ridge(to end: CGPoint, height: CGFloat) {
        let color = HiveInk(0.62, 0.34, 0.12)
        // Stacked strokes make a solid ridge from any direction.
        for up in stride(from: CGFloat(0), through: height, by: 2) {
            let t = up / height
            brush.line(CGPoint(x: 0, y: -up), CGPoint(x: end.x, y: end.y - up), color.darker(0.45 * (1 - t)), 17 - 5 * t)
        }
        brush.line(CGPoint(x: -2, y: -height - 1), CGPoint(x: end.x - 2, y: end.y - height - 1), HiveInk(0.94, 0.66, 0.30, 0.9), 4)
    }

    // MARK: Decorations

    func decoration(_ variant: Int) {
        slab(.decoration, top: HiveInk(0.66, 0.76, 0.40))
        let cg = brush.cg
        cg.saveGState()
        cg.translateBy(x: 0, y: -2)
        cg.scaleBy(x: 0.55, y: 0.55)
        let plants = HivePlantArt(brush: brush)
        switch variant {
        // Daisy, poppy and cornflower.
        case 0...2: plants.draw(variant)
        case 3: plants.draw(3)
        // Bluebells.
        case 4: plants.draw(6)
        case 5: dewBowl()
        case 6: cairn()
        case Balance.firstSeasonVariant...:
            if let season = SeasonBook.look(ofVariant: variant) { plants.season(season.bloom, slot: season.slot) }
        default: honeyLantern()
        }
        cg.restoreGState()
    }

    /// A wax bowl with a drop of dew.
    private func dewBowl() {
        brush.prism(24, topRadius: 40, from: 0, to: 34, .paleWax, top: .wax)
        brush.shade(brush.polygon(brush.corners(33, z: 34)), HiveInk(0.52, 0.78, 0.94), HiveInk(0.80, 0.94, 1))
        brush.fill(brush.oval(CGPoint(x: -9, y: -39), 18, 6), HiveInk(1, 1, 1, 0.8))
        brush.fill(brush.oval(CGPoint(x: 12, y: -31), 7, 3), HiveInk(1, 1, 1, 0.7))
    }

    /// Four pebbles, one on the other.
    private func cairn() {
        for (x, y, w) in [(0.0, -11.0, 58.0), (3.0, -33.0, 44.0), (-2.0, -51.0, 32.0), (2.0, -66.0, 20.0)] {
            let stone = brush.oval(CGPoint(x: CGFloat(x), y: CGFloat(y)), CGFloat(w), CGFloat(w) * 0.5)
            brush.shade(stone, HiveInk(0.90, 0.88, 0.83), HiveInk(0.60, 0.57, 0.55))
            brush.stroke(stone, HiveInk(0.36, 0.32, 0.30), 2)
        }
    }

    /// A drop of honey glowing on a bent stalk.
    private func honeyLantern() {
        let stalk = CGMutablePath()
        stalk.move(to: CGPoint(x: -14, y: 0))
        stalk.addCurve(to: CGPoint(x: 16, y: -80), control1: CGPoint(x: -22, y: -60), control2: CGPoint(x: -4, y: -104))
        brush.stroke(stalk, HiveInk.leaf.darker(0.4), 7)
        brush.stroke(stalk, .leaf, 4)
        brush.glow(CGRect(x: -22, y: -100, width: 76, height: 76), HiveInk(1, 0.82, 0.35, 0.65))
        let drop = CGMutablePath()
        drop.move(to: CGPoint(x: 16, y: -82))
        drop.addCurve(to: CGPoint(x: 16, y: -40), control1: CGPoint(x: 18, y: -68), control2: CGPoint(x: 46, y: -42))
        drop.addCurve(to: CGPoint(x: 16, y: -82), control1: CGPoint(x: -14, y: -42), control2: CGPoint(x: 14, y: -68))
        drop.closeSubpath()
        brush.shade(drop, .nectar.lighter(0.4), .honey)
        brush.stroke(drop, .honey.darker(0.55), 2)
        brush.fill(brush.oval(CGPoint(x: 10, y: -54), 5, 9), HiveInk(1, 1, 1, 0.8))
    }

    // MARK: Things to clear away

    /// How far an obstacle rises above the middle of its cells, in points. For rocks and ruins art/buildings/install.py prints it.
    static func obstacleHeight(_ look: Int) -> CGFloat {
        switch look {
        case 3: return 56
        case 4: return 73
        case 5: return 72
        case 6: return 68
        default: return 24
        }
    }

    /// 0 twig, 1 pebble, 2 leaf, 3 rock, 4 boulder, 5 and 6 ruins.
    func obstacle(_ look: Int) {
        brush.fill(brush.oval(CGPoint(x: 3, y: 3), 52, 22), HiveInk(0.18, 0.10, 0.04, 0.32))
        switch look {
        case 0:
            brush.beam(CGPoint(x: -25, y: 5), CGPoint(x: 25, y: -11), .bark, 8)
            brush.beam(CGPoint(x: -3, y: -3), CGPoint(x: -14, y: -19), .bark, 5)
            brush.beam(CGPoint(x: 9, y: -6), CGPoint(x: 20, y: 5), .bark, 4)
        case 1:
            for (x, y, w) in [(7.0, -10.0, 40.0), (-13.0, -4.0, 28.0)] {
                let stone = brush.oval(CGPoint(x: CGFloat(x), y: CGFloat(y)), CGFloat(w), CGFloat(w) * 0.68)
                brush.shade(stone, HiveInk(0.76, 0.72, 0.64), HiveInk(0.56, 0.50, 0.44))
                brush.stroke(stone, HiveInk(0.36, 0.31, 0.27), 1.6)
                brush.fill(brush.oval(CGPoint(x: CGFloat(x) - CGFloat(w) * 0.16, y: CGFloat(y) - CGFloat(w) * 0.16), CGFloat(w) * 0.3, CGFloat(w) * 0.12), HiveInk(1, 1, 1, 0.5))
            }
        case 3...:
            // A stand-in; the real ones are pictures.
            let size: CGFloat = look == 4 ? 128 : 104
            let stone = brush.oval(CGPoint(x: 0, y: -size * 0.25), size, size * 0.8)
            brush.shade(stone, HiveInk(0.70, 0.68, 0.68), HiveInk(0.44, 0.42, 0.44))
            brush.stroke(stone, HiveInk(0.30, 0.27, 0.26), 2)
        default:
            let leaf = CGMutablePath()
            leaf.move(to: CGPoint(x: -29, y: 4))
            leaf.addQuadCurve(to: CGPoint(x: 29, y: -10), control: CGPoint(x: -8, y: -32))
            leaf.addQuadCurve(to: CGPoint(x: -29, y: 4), control: CGPoint(x: 12, y: 18))
            leaf.closeSubpath()
            // Dry and dull, close to the floor's own color: rubbish should not catch the eye.
            brush.shade(leaf, HiveInk(0.70, 0.52, 0.30), HiveInk(0.58, 0.40, 0.22))
            brush.stroke(leaf, HiveInk(0.42, 0.26, 0.12, 0.8), 1.4)
            brush.line(CGPoint(x: -27, y: 3), CGPoint(x: 24, y: -8), HiveInk(0.42, 0.20, 0.08, 0.7), 1.6)
            for x in [CGFloat(-12), 0, 12] {
                brush.line(CGPoint(x: x, y: -x * 0.2 - 2), CGPoint(x: x + 7, y: -x * 0.2 - 12), HiveInk(0.42, 0.20, 0.08, 0.5), 1.2)
            }
        }
    }

    // MARK: Building site, scaffolding and gate

    /// Bare foundations with the first blocks of wax, for a structure that isn't there yet.
    func site(_ kind: StructureKind) {
        slab(kind, top: HiveInk(0.66, 0.48, 0.27))
        scaled(kind) {
            for x in [CGFloat(-34), 34] {
                brush.prism(24, topRadius: 22, x: x, y: -14, from: 13, to: 33, .wax)
            }
            brush.prism(24, topRadius: 22, x: -2, y: 18, from: 13, to: 29, .paleWax)
            brush.prism(20, topRadius: 18, x: -34, y: -14, from: 33, to: 49, .paleWax)
        }
    }

    /// Stalks and wax lattice around a structure being worked on. `height` is in world points.
    func scaffold(_ kind: StructureKind, height worldHeight: CGFloat) {
        let height = worldHeight / HiveLayout.artScale(kind)
        scaled(kind) {
            let stalk = HiveInk(0.78, 0.66, 0.34)
            let feet = brush.corners(kind == .queensChamber ? 100 : 88, z: 0)
            func up(_ i: Int, _ z: CGFloat) -> CGPoint { CGPoint(x: feet[i].x, y: feet[i].y - z) }
            let floors = max(1, Int(height / 44))
            let step = height / CGFloat(floors)
            for (a, b) in [(2, 3), (0, 1), (1, 2)] {
                for floor in 0..<floors {
                    let z = CGFloat(floor) * step
                    brush.line(up(a, z), up(b, z + step), HiveInk.paleWax.alpha(0.9), 3)
                    brush.line(up(b, z), up(a, z + step), HiveInk.paleWax.alpha(0.9), 3)
                    brush.beam(up(a, z + step), up(b, z + step), stalk, 5)
                }
            }
            for i in 0...3 { brush.beam(up(i, -2), up(i, height + 9), stalk, 7) }
        }
    }

    /// The gate: a ring of comb standing at the edge, and a landing board in front of it.
    func gate() {
        let board = brush.polygon([brush.at(-52, 6, 0), brush.at(52, 6, 0), brush.at(74, 92, 0), brush.at(-74, 92, 0)])
        let front = brush.polygon([brush.at(-74, 92, 0), brush.at(74, 92, 0), brush.at(74, 92, -9), brush.at(-74, 92, -9)])
        brush.fill(front, HiveInk.bark.darker(0.35))
        brush.shade(board, HiveInk.bark.lighter(0.25), HiveInk.bark.lighter(0.5))
        for x in [CGFloat(-0.6), -0.2, 0.2, 0.6] {
            brush.line(brush.at(x * 52, 6), brush.at(x * 74, 92), HiveInk.bark.darker(0.2).alpha(0.6), 2)
        }
        brush.stroke(board, HiveInk.bark.darker(0.5), 2)

        // Two pillars of comb and a lintel, open in the middle.
        for side in [CGFloat(-1), CGFloat(1)] {
            brush.prism(25, topRadius: 21, x: side * 72, y: 0, from: 0, to: 58, .wax)
            brush.prism(23, topRadius: 14, x: side * 70, y: 0, from: 58, to: 82, .honey.lighter(0.15))
        }
        let span = CGMutablePath()
        span.move(to: brush.at(-66, 0, 66))
        span.addQuadCurve(to: brush.at(66, 0, 66), control: brush.at(0, 0, 148))
        brush.stroke(span, .propolis.darker(0.3), 23)
        brush.stroke(span, .wax, 19)
        brush.stroke(span, .paleWax, 5)
        for t in [CGFloat(-0.62), -0.32, 0, 0.32, 0.62] {
            let z = 66 + 41 * (1 - t * t)
            brush.fill(HiveLayout.hexPath(center: brush.at(t * 66, 0, z), radius: 6.5), .honey)
        }
    }
}
