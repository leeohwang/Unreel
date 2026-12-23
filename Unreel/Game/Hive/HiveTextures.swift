import SpriteKit
import UIKit

/// SpriteKit textures for the hive: the final image when it is in the asset
/// catalog, otherwise a drawn placeholder. Each is made once and kept.
///
/// ## Final art for structures and the gate
/// Names, best match first: "structure-honeyStores-3" (that level), then
/// "structure-honeyStores" (every level). The same goes for the other five
/// structures. Also: "hive-plot", "hive-gate", "bee-worker", "bee-queen",
/// "hive-background".
/// - Canvas: 260 x 300 points (780 x 900 pixels at 3x), transparent, no ground shadow.
/// - Anchor: the middle of the base sits 130 points from the left and 70 points
///   from the bottom, so 50% across and 23.3% up.
/// - Footprint: a flat-topped hexagon around that point, 220 points wide and 118 deep.
/// - The structure may rise up to 220 points above the anchor. Light from the upper left.
/// - Bees face right, seen from the side, on a 46 x 36 point canvas (the queen on
///   60 x 36), wings included. "hive-background" replaces the whole ground
///   (1400 x 1960 points).
enum HiveTextures {
    static let canvas = CGSize(width: 260, height: 300)
    static let anchor = CGPoint(x: 0.5, y: 70.0 / 300.0)

    private static var cache: [String: SKTexture] = [:]

    // MARK: Structures

    static func structure(_ kind: StructureKind, level: Int) -> SKTexture {
        let base = Art.imageName(kind)
        return cached("\(base)-\(level)", fallback: base) {
            onCanvas { $0.draw(kind, level: level) }
        }
    }

    static var plot: SKTexture { cached("hive-plot") { onCanvas { $0.plot() } } }
    static var plusSign: SKTexture { cached("hive-plot-sign") { onCanvas { $0.plusSign() } } }
    static var gate: SKTexture { cached("hive-gate") { onCanvas { $0.gate() } } }

    static func scaffold(height: CGFloat) -> SKTexture {
        // A few heights are enough, so upgrades share pictures.
        let rounded = (height / 20).rounded() * 20
        return cached("hive-scaffold-\(Int(rounded))") { onCanvas { $0.scaffold(height: rounded) } }
    }

    // MARK: Ground

    static let backgroundImage: SKTexture? = {
        guard let image = UIImage(named: Art.hiveBackgroundImageName) else { return nil }
        return SKTexture(image: image)
    }()

    /// The meadow, drawn small and stretched: it is only soft patches of color.
    static var meadow: SKTexture {
        cached("hive-meadow") {
            let size = CGSize(width: 280, height: 392)
            return draw(size) { brush in
                brush.fill(CGPath(rect: CGRect(origin: .zero, size: size), transform: nil), meadowInk)
                var random = HiveRandom(7)
                for i in 0..<90 {
                    let w = random.between(40, 130)
                    let spot = CGRect(x: random.between(-40, 260), y: random.between(-30, 380), width: w, height: w * 0.6)
                    brush.glow(spot, i % 2 == 0 ? HiveInk(0.68, 0.84, 0.36, 0.45) : HiveInk(0.28, 0.52, 0.24, 0.40))
                }
                // Warm bare earth under the colony, and sunlight from the upper left.
                brush.glow(CGRect(x: 18, y: 58, width: 244, height: 284), HiveInk(0.86, 0.72, 0.38, 0.95))
                brush.glow(CGRect(x: -120, y: -140, width: 330, height: 330), HiveInk(1, 0.97, 0.70, 0.40))
            }
        }
    }
    static let meadowInk = HiveInk(0.49, 0.71, 0.31)

    /// Ground tiles come in four shades.
    static func tile(_ variant: Int) -> SKTexture {
        cached("hive-tile-\(variant)") {
            draw(CGSize(width: 124, height: 78)) { brush in
                brush.cg.translateBy(x: 62, y: 36)
                let shades = [HiveInk(0.93, 0.79, 0.48), HiveInk(0.90, 0.74, 0.42), HiveInk(0.95, 0.83, 0.55), HiveInk(0.87, 0.75, 0.44)]
                let color = shades[variant % shades.count]
                let r: CGFloat = 57
                brush.fill(brush.polygon(brush.corners(r, z: -5)), HiveInk(0.62, 0.44, 0.20, 0.8))
                let top = brush.polygon(brush.corners(r, z: 0))
                brush.shade(top, color.lighter(0.12), color)
                brush.stroke(top, color.lighter(0.5).alpha(0.8), 1.5)
                brush.stroke(brush.polygon(brush.corners(r * 0.8, z: 0)), color.darker(0.18).alpha(0.45), 1.5)
            }
        }
    }

    static let plantCount = 8
    /// Meadow plants, tall as trees next to a bee. The foot is at the bottom middle.
    static func plant(_ variant: Int) -> SKTexture {
        cached("hive-plant-\(variant)") {
            draw(CGSize(width: 100, height: 150)) { brush in
                brush.cg.translateBy(x: 50, y: 144)
                HivePlantArt(brush: brush).draw(variant)
            }
        }
    }

    // MARK: Bees and what they carry

    static let beeSize = CGSize(width: 46, height: 36)
    static let queenSize = CGSize(width: 60, height: 36)
    /// Final bee art has its wings in the picture, so none are added.
    static let hasBeeImage = UIImage(named: Art.beeImageName) != nil
    static let hasQueenImage = UIImage(named: "bee-queen") != nil

    static var bee: SKTexture { cached(Art.beeImageName) { draw(beeSize) { HiveBeeArt(brush: $0).worker() } } }
    static var queen: SKTexture { cached("bee-queen") { draw(queenSize) { HiveBeeArt(brush: $0).queen() } } }
    /// One wing, pointing up. It turns around its foot.
    static var wing: SKTexture { cached("hive-wing") { draw(CGSize(width: 18, height: 24)) { HiveBeeArt(brush: $0).wing() } } }

    static func drop(_ load: BeeLoad) -> SKTexture {
        cached("hive-drop-\(load.rawValue)") { draw(CGSize(width: 16, height: 18)) { HiveBeeArt(brush: $0).load(load) } }
    }

    // MARK: Effects

    /// A soft white spot. Sprites tint it.
    static var glow: SKTexture {
        cached("hive-glow") {
            draw(CGSize(width: 64, height: 64)) { $0.glow(CGRect(x: 0, y: 0, width: 64, height: 64), HiveInk(1, 1, 1)) }
        }
    }
    static var shadow: SKTexture {
        cached("hive-shadow") {
            draw(CGSize(width: 64, height: 40)) { brush in
                brush.glow(CGRect(x: 0, y: 0, width: 64, height: 40), HiveInk(0.15, 0.10, 0.05, 0.75))
            }
        }
    }
    static var sparkle: SKTexture {
        cached("hive-sparkle") {
            draw(CGSize(width: 24, height: 24)) { brush in
                let path = CGMutablePath()
                path.move(to: CGPoint(x: 12, y: 0))
                for corner in [CGPoint(x: 24, y: 12), CGPoint(x: 12, y: 24), CGPoint(x: 0, y: 12), CGPoint(x: 12, y: 0)] {
                    path.addQuadCurve(to: corner, control: CGPoint(x: 12, y: 12))
                }
                path.closeSubpath()
                brush.fill(path, HiveInk(1, 0.96, 0.72))
            }
        }
    }

    // MARK: Making textures

    private static func cached(_ name: String, fallback: String? = nil, _ make: () -> UIImage) -> SKTexture {
        if let ready = cache[name] { return ready }
        let image = UIImage(named: name) ?? fallback.flatMap { UIImage(named: $0) } ?? make()
        let texture = SKTexture(image: image)
        cache[name] = texture
        return texture
    }

    private static func draw(_ size: CGSize, _ body: (HiveBrush) -> Void) -> UIImage {
        UIGraphicsImageRenderer(size: size).image { body(HiveBrush(cg: $0.cgContext)) }
    }

    private static func onCanvas(_ body: (HiveStructureArt) -> Void) -> UIImage {
        draw(canvas) { brush in
            brush.cg.translateBy(x: canvas.width * anchor.x, y: canvas.height * (1 - anchor.y))
            body(HiveStructureArt(brush: brush))
        }
    }
}
