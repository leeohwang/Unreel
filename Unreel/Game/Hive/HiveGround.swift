import UIKit

/// The comb seen from above: 469 cells drawn into a few pictures, once. The pictures
/// are made away from the main thread, so the app doesn't wait for them at launch;
/// until they are ready, the meadow's own soft patch of wax stands in.
///
/// Nothing here touches SpriteKit or the texture cache, so it is safe to call from any thread.
enum HiveGround {
    /// The part of the world the pictures cover, with y pointing up.
    static let area = CGRect(x: -960, y: -640, width: 1920, height: 1280)
    static let columns = 3
    static let rows = 2
    /// World points along each side of a picture, and the pixels it is drawn with (a
    /// power of two, so it can have mipmaps and stays calm when seen from far away).
    static let side: CGFloat = 640
    private static let pixels: CGFloat = 1024
    /// Pictures reach a little into each other, so no seam shows.
    static let overlap: CGFloat = 1

    private struct Tile {
        var x: CGFloat
        /// Along the ground, towards the viewer, before the tilt.
        var y: CGFloat
        var shade: Int
        var isPath: Bool
        var isRim: Bool
    }

    /// Every cell, back to front, and a few more that lead from the gate into the meadow.
    private static let tiles: [Tile] = {
        var random = HiveRandom(21)
        var list: [Tile] = []
        func add(_ hex: Hex, isPath: Bool) {
            list.append(Tile(x: HiveLayout.cellWidth * (CGFloat(hex.q) + CGFloat(hex.r) / 2),
                             y: HiveLayout.rowStep * CGFloat(hex.r),
                             shade: Int(random.between(0, 1.99)), isPath: isPath,
                             isRim: hex.distance(to: .zero) >= Balance.combRadius))
        }
        for hex in HiveMap.allCells { add(hex, isPath: !GameState.isBuildable(hex)) }
        for r in (Balance.combRadius + 1)...(Balance.combRadius + 3) {
            for q in -12...2 where abs(CGFloat(q) + CGFloat(r) / 2) < 1.2 { add(Hex(q, r), isPath: true) }
        }
        return list
    }()

    /// The middle of picture `index` in the world.
    static func middle(of index: Int) -> CGPoint {
        CGPoint(x: area.minX + side * (CGFloat(index % columns) + 0.5),
                y: area.maxY - side * (CGFloat(index / columns) + 0.5))
    }

    /// One of the `columns * rows` pictures.
    static func picture(_ index: Int) -> UIImage {
        let middle = middle(of: index)
        let reach = side + overlap * 2
        return draw(CGSize(width: pixels, height: pixels), worldSize: CGSize(width: reach, height: reach), middle: middle) { brush in
            let near = tiles.filter {
                abs($0.x - middle.x) < reach / 2 + 60 && abs($0.y * HiveLayout.tilt + middle.y) < reach / 2 + 60
            }
            let radius = HiveLayout.cellRadius
            for tile in near where tile.isRim || tile.isPath {
                brush.cellSkirt(radius, x: tile.x, y: tile.y, z: 0, depth: tile.isPath ? 5 : 17, HiveInk(0.66, 0.46, 0.22))
            }
            // Two close shades of a deeper, quieter ochre: the floor is a calm field, and the
            // pale wax of the chambers is the brightest thing on it.
            let shades = [HiveInk(0.80, 0.63, 0.36), HiveInk(0.78, 0.61, 0.34)]
            for tile in near {
                let top = brush.polygon(brush.cellCorners(radius, x: tile.x, y: tile.y))
                if tile.isPath {
                    // Trodden smooth by many feet: darker, without the pressed-in rim.
                    let earth = shades[tile.shade].darker(0.26)
                    brush.fill(top, earth)
                    brush.stroke(top, earth.lighter(0.15).alpha(0.6), 1.2)
                    let spot = brush.at(tile.x, tile.y)
                    brush.fill(brush.oval(spot, 52, 26), earth.lighter(0.14).alpha(0.7))
                } else {
                    let color = shades[tile.shade]
                    brush.fill(top, color)
                    // One faint line per cell: enough to read as comb, too little to compete.
                    brush.stroke(top, color.darker(0.22).alpha(0.38), 1.6)
                }
            }
        }
    }

    /// Bright outlines of every cell that can be built on, shown while something is being placed.
    static func grid() -> UIImage {
        draw(CGSize(width: 1536, height: 1024), worldSize: area.size, middle: .zero) { brush in
            let lines = CGMutablePath()
            for hex in HiveMap.allCells where GameState.isBuildable(hex) {
                let x = HiveLayout.cellWidth * (CGFloat(hex.q) + CGFloat(hex.r) / 2)
                lines.addLines(between: brush.cellCorners(HiveLayout.cellRadius - 1.5, x: x, y: HiveLayout.rowStep * CGFloat(hex.r)))
                lines.closeSubpath()
            }
            brush.stroke(lines, HiveInk(1, 1, 1, 0.9), 2.2)
        }
    }

    private static func draw(_ pixels: CGSize, worldSize: CGSize, middle: CGPoint, _ body: (HiveBrush) -> Void) -> UIImage {
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.opaque = false
        // Ordinary color takes half the memory of extended color.
        format.preferredRange = .standard
        return UIGraphicsImageRenderer(size: pixels, format: format).image { context in
            let cg = context.cgContext
            cg.scaleBy(x: pixels.width / worldSize.width, y: pixels.height / worldSize.height)
            // Pictures have y pointing down, the world has it pointing up.
            cg.translateBy(x: worldSize.width / 2 - middle.x, y: worldSize.height / 2 + middle.y)
            body(HiveBrush(cg: cg))
        }
    }
}
