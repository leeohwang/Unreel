import SpriteKit
import UIKit

/// SpriteKit textures for the hive: the final image when it is in the asset
/// catalog, otherwise a drawn placeholder. Each is made once and kept.
/// The buildings and plants in the catalog are rendered from the models in art/buildings.
///
/// ## Final art
/// Add a transparent image with one of these names to Assets.xcassets and it is used
/// instead of the placeholder. Export at 3x the size in points. Draw no ground
/// shadow (except under twigs, pebbles and leaves). Light comes from the upper left.
///
/// The anchor is the middle of the cells the structure covers, given in points from the
/// left and from the bottom of the canvas. A comb cell is a pointy-topped hexagon,
/// 72 points wide and 52 deep as seen on screen; rows are 39 points apart.
///
/// | Names                                              | Covers  | Canvas    | Anchor   |
/// |----------------------------------------------------|---------|-----------|----------|
/// | structure-queensChamber                            | 7 cells | 320 x 350 | 160, 80  |
/// | structure-broodNursery, -ripeningGallery,          |         |           |          |
/// |   -honeyStores, -waxWorks                          | 4 cells | 220 x 290 | 110, 76  |
/// | structure-nectarCells, -pollenPantry, -guardPost   | 3 cells | 200 x 270 | 100, 62  |
/// | structure-wall                                     | 1 cell  | 100 x 120 | 50, 36   |
/// | structure-decoration                               | 1 cell  | 100 x 120 | 50, 36   |
/// | hive-twig, hive-pebble, hive-leaf                  | 1 cell  | 100 x 120 | 50, 36   |
/// | hive-rock-4 (boulder)                              | 4 cells | 220 x 290 | 110, 76  |
/// | hive-rock-3 (rock)                                 | 3 cells | 200 x 270 | 100, 62  |
/// | hive-ruin-honeyStores, hive-ruin-guardPost         | as built| as above  | as above |
/// | hive-site-7, hive-site-4, hive-site-3 (just begun) | as above| as above  | as above |
/// | hive-scaffold-7-80 (cells, height in steps of 20)  | as above| as above  | as above |
/// | hive-plant-0 to hive-plant-7                       | -       | 100 x 150 | 50, 6    |
/// | hive-gate                                          | -       | 320 x 350 | 160, 80  |
///
/// - Levels: "structure-honeyStores-3" is used for that level only and wins over
///   "structure-honeyStores", which is used for every level.
/// - Four cells form a diamond (one behind, two side by side, one in front). Three cells
///   form a triangle with two behind and one in front.
/// - Walls: "structure-wall-0" to "structure-wall-63" are the pieces that join up. The
///   number adds 1 for a wall to the right, 2 upper right, 4 upper left, 8 left,
///   16 lower left, 32 lower right. "structure-wall" alone is used for all of them.
/// - Decorations: "structure-decoration-0" to "-7" are the daisy, poppy, cornflower,
///   clover, bluebells, dew bowl, pebble stack and honey lantern. A season's two flowers
///   are "structure-decoration-snowdrop-1" and "-2", with the season's `Bloom.key`.
/// - How high each chamber rises is in `HiveStructureArt.height`; keep it in step with the pictures.
/// - Bees and wasps: see BeeArt.swift.
/// - "hive-comb" replaces the drawn cells: 1920 x 1280 points around the middle of the comb.
/// - "hive-background" replaces the meadow and the comb: 3200 x 2200 points.
enum HiveTextures {
    /// The size of a picture and where the middle of the structure's base is in it.
    struct Canvas {
        var size: CGSize
        /// From the left and the bottom, 0...1, as SpriteKit wants it.
        var anchor: CGPoint

        init(_ width: CGFloat, _ height: CGFloat, foot: CGFloat) {
            size = CGSize(width: width, height: height)
            anchor = CGPoint(x: 0.5, y: foot / height)
        }
    }

    static let largeCanvas = Canvas(320, 350, foot: 80)
    static let smallCanvas = Canvas(100, 120, foot: 36)

    static func canvas(_ kind: StructureKind) -> Canvas { canvas(cells: Balance.footprint(kind).count) }

    static func canvas(cells: Int) -> Canvas {
        switch cells {
        case 7: return largeCanvas
        case 4: return Canvas(220, 290, foot: 76)
        case 3: return Canvas(200, 270, foot: 62)
        default: return smallCanvas
        }
    }

    private static var cache: [String: SKTexture] = [:]
    private static var pictures: [String: UIImage] = [:]

    // MARK: Structures

    /// `variant` is the look of a decoration, or which neighbors a wall piece joins.
    static func structure(_ kind: StructureKind, level: Int, variant: Int = 0) -> SKTexture {
        cached(pictureName(kind, level: level, variant: variant), fallback: Art.imageName(kind)) {
            drawn(kind, level: level, variant: variant)
        }
    }

    /// The same picture for lists and sheets, without the empty space over it.
    static func picture(_ kind: StructureKind, level: Int = 1, variant: Int = 0) -> UIImage {
        let name = pictureName(kind, level: level, variant: variant)
        if let ready = pictures[name] { return ready }
        let image = UIImage(named: name) ?? UIImage(named: Art.imageName(kind)) ?? drawn(kind, level: level, variant: variant)
        let ready = small(trimmed(image, on: canvas(kind), top: HiveStructureArt.height(kind, level: level)))
        pictures[name] = ready
        return ready
    }

    /// Cuts away what is higher than `top` points over the middle of the base.
    private static func trimmed(_ image: UIImage, on canvas: Canvas, top: CGFloat) -> UIImage {
        guard let pixels = image.cgImage else { return image }
        let scale = CGFloat(pixels.width) / canvas.size.width
        let over = canvas.size.height * (1 - canvas.anchor.y) - top - 8
        guard over > 1 else { return image }
        let rest = CGRect(x: 0, y: over * scale, width: CGFloat(pixels.width), height: CGFloat(pixels.height) - over * scale)
        guard let cut = pixels.cropping(to: rest) else { return image }
        return UIImage(cgImage: cut, scale: scale, orientation: .up)
    }

    /// No list shows a picture taller than 88 points. Shrunk well once, it stays clean in the
    /// smallest icons too, where SwiftUI alone would leave jagged edges.
    private static func small(_ image: UIImage) -> UIImage {
        let most: CGFloat = 88
        guard image.size.height > most else { return image }
        let size = CGSize(width: image.size.width * most / image.size.height, height: most)
        return UIGraphicsImageRenderer(size: size).image { context in
            context.cgContext.interpolationQuality = .high
            image.draw(in: CGRect(origin: .zero, size: size))
        }
    }

    private static func pictureName(_ kind: StructureKind, level: Int, variant: Int) -> String {
        // A season's flower looks the same every year.
        if kind == .decoration, let season = SeasonBook.look(ofVariant: variant) {
            return "\(Art.imageName(kind))-\(season.bloom.key)-\(season.slot)"
        }
        return "\(Art.imageName(kind))-\(kind.isInstant ? variant : level)"
    }

    private static func drawn(_ kind: StructureKind, level: Int, variant: Int) -> UIImage {
        onCanvas(canvas(kind)) { art in
            switch kind {
            case .wall: art.wall(joins: variant)
            case .decoration: art.decoration(variant)
            default: art.draw(kind, level: level)
            }
        }
    }

    /// A structure whose first build is under way.
    static func site(_ kind: StructureKind) -> SKTexture {
        cached("hive-site-\(Balance.footprint(kind).count)") { onCanvas(canvas(kind)) { $0.site(kind) } }
    }

    static func scaffold(_ kind: StructureKind, height: CGFloat) -> SKTexture {
        // A few heights are enough, so upgrades share pictures.
        let rounded = max(20, (height / 20).rounded() * 20)
        return cached("hive-scaffold-\(Balance.footprint(kind).count)-\(Int(rounded))") {
            onCanvas(canvas(kind)) { $0.scaffold(kind, height: rounded) }
        }
    }

    static func obstacle(_ look: Int) -> SKTexture {
        cached(obstacleName(look)) { onCanvas(canvas(cells: Balance.obstacleFootprint(look).count)) { $0.obstacle(look) } }
    }

    /// What a chamber looks like in ruins, for the kinds that lie about as ruins.
    static func ruin(_ kind: StructureKind) -> SKTexture? { Balance.ruins.first { $0.value == kind }.map { obstacle($0.key) } }

    static func obstaclePicture(_ look: Int) -> UIImage {
        let name = obstacleName(look)
        if let ready = pictures[name] { return ready }
        let space = canvas(cells: Balance.obstacleFootprint(look).count)
        var image = UIImage(named: name) ?? onCanvas(space) { $0.obstacle(look) }
        if look >= 3 { image = small(trimmed(image, on: space, top: HiveStructureArt.obstacleHeight(look))) }
        pictures[name] = image
        return image
    }

    private static func obstacleName(_ look: Int) -> String {
        switch look {
        case 0: return "hive-twig"
        case 1: return "hive-pebble"
        case 3: return "hive-rock-3"
        case 4: return "hive-rock-4"
        case 5...: return "hive-ruin-\((Balance.ruins[look] ?? .honeyStores).rawValue)"
        default: return "hive-leaf"
        }
    }

    static var gate: SKTexture { cached("hive-gate") { onCanvas(largeCanvas) { $0.gate() } } }

    // MARK: Ground

    static let backgroundImage: SKTexture? = {
        guard let image = UIImage(named: Art.hiveBackgroundImageName) else { return nil }
        return SKTexture(image: image)
    }()
    static let combImage: SKTexture? = {
        guard let image = UIImage(named: "hive-comb") else { return nil }
        return SKTexture(image: image)
    }()

    /// The meadow, drawn small and stretched: it is only soft patches of color.
    static var meadow: SKTexture {
        cached("hive-meadow") {
            let size = CGSize(width: 320, height: 220)
            return draw(size) { brush in
                brush.fill(CGPath(rect: CGRect(origin: .zero, size: size), transform: nil), meadowInk)
                var random = HiveRandom(7)
                for i in 0..<90 {
                    let w = random.between(30, 95)
                    let spot = CGRect(x: random.between(-30, 300), y: random.between(-20, 210), width: w, height: w * 0.6)
                    brush.glow(spot, i % 2 == 0 ? HiveInk(0.68, 0.84, 0.36, 0.45) : HiveInk(0.28, 0.52, 0.24, 0.40))
                }
                // Warm bare earth around the comb, and sunlight from the upper left.
                brush.glow(CGRect(x: 38, y: 30, width: 244, height: 160), HiveInk(0.80, 0.68, 0.36, 0.95))
                brush.glow(CGRect(x: -40, y: -50, width: 250, height: 200), HiveInk(1, 0.97, 0.70, 0.30))
                // A stand-in for the comb, until its cells are drawn (see HiveGround). One point is ten in the world.
                let comb = HiveLayout.combRect
                let middle = CGPoint(x: size.width / 2, y: size.height / 2)
                // A little smaller than the comb, so it stays hidden behind the cells later.
                let halfWidth = comb.width / 20 * 0.95, halfHeight = comb.height / 20 * 0.95
                brush.fill(brush.polygon([
                    CGPoint(x: middle.x - halfWidth, y: middle.y), CGPoint(x: middle.x - halfWidth / 2, y: middle.y - halfHeight),
                    CGPoint(x: middle.x + halfWidth / 2, y: middle.y - halfHeight), CGPoint(x: middle.x + halfWidth, y: middle.y),
                    CGPoint(x: middle.x + halfWidth / 2, y: middle.y + halfHeight), CGPoint(x: middle.x - halfWidth / 2, y: middle.y + halfHeight),
                ]), HiveInk(0.91, 0.77, 0.46))
            }
        }
    }
    static let meadowInk = HiveInk(0.49, 0.71, 0.31)

    /// One cell, white, to be tinted: footprints and highlights.
    static let cellMarkSize = CGSize(width: 76, height: 56)
    static var cellMark: SKTexture {
        cached("hive-cell-mark") {
            draw(cellMarkSize) { brush in
                brush.cg.translateBy(x: cellMarkSize.width / 2, y: cellMarkSize.height / 2)
                let shape = brush.polygon(brush.cellCorners(HiveLayout.cellRadius - 2))
                brush.fill(shape, HiveInk(1, 1, 1, 0.50))
                brush.stroke(shape, HiveInk(1, 1, 1, 0.95), 3)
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

    /// The square every bee and wasp is drawn in. The body, its wings and its shut eyes all
    /// share it, so they fit together when laid on top of each other.
    static let beeSize = CGSize(width: 84, height: 84)
    /// Where the feet and the root of the wings are in it, from the left and the bottom.
    static let beeFeet = CGPoint(x: 0.515, y: 0.093)

    struct Wing {
        var texture: SKTexture
        /// Where it turns, in the square.
        var root: CGPoint
        /// How far below its place in the picture it sits: asleep, a bee is down on the ground.
        var drop: CGFloat
        /// How far it turns to lie folded.
        var fold: CGFloat
        /// Drawn over her back, where it grows out of the fur, instead of behind her.
        var isInFront = false
        /// Seconds for one stroke. Big wings are heavy.
        var stroke: TimeInterval = 0.06
    }

    /// The near wing and the far one, each bee her own. art/bees/render.py prints the roots.
    static func wings(_ look: BeeLook, asleep: Bool = false) -> [Wing] {
        let near: CGPoint, far: CGPoint, fold: CGFloat
        var drop: CGFloat = 0
        // Behind the arm on her hip, the Builder's and the Guard's shoulders and the Drone's headphones.
        let isBehind = [.builder, .guardBee, .drone, .queen].contains(look)
        // The big ones are heavy, and nothing about the Drone or the Undertaker is quick.
        let stroke: TimeInterval = [.fanner, .undertaker, .drone, .queen].contains(look) ? 0.10 : 0.06
        switch look {
        case .nurse:
            (near, far, fold, drop) = (CGPoint(x: 0.368, y: 0.392), CGPoint(x: 0.398, y: 0.441), 0.21, 0.060)
        case .builder:
            (near, far, fold, drop) = (CGPoint(x: 0.451, y: 0.592), CGPoint(x: 0.524, y: 0.596), 1.20, 0.029)
        case .receiver:
            (near, far, fold, drop) = (CGPoint(x: 0.251, y: 0.504), CGPoint(x: 0.290, y: 0.578), 0.31, 0.052)
        case .fanner:
            (near, far, fold, drop) = (CGPoint(x: 0.441, y: 0.494), CGPoint(x: 0.495, y: 0.525), 0.65, 0.024)
        case .guardBee:
            // Hers are laid back over the other shoulder.
            (near, far, fold) = (CGPoint(x: 0.724, y: 0.549), CGPoint(x: 0.685, y: 0.607), -0.28)
        case .undertaker:
            (near, far, fold, drop) = (CGPoint(x: 0.300, y: 0.569), CGPoint(x: 0.320, y: 0.630), 0.60, 0.024)
        case .forager:
            (near, far, fold, drop) = (CGPoint(x: 0.417, y: 0.577), CGPoint(x: 0.485, y: 0.643), 1.10, 0.029)
        case .scout:
            (near, far, fold, drop) = (CGPoint(x: 0.398, y: 0.476), CGPoint(x: 0.417, y: 0.527), 0.85, 0.014)
        case .drone:
            (near, far, fold, drop) = (CGPoint(x: 0.290, y: 0.591), CGPoint(x: 0.339, y: 0.649), 0.59, 0.081)
        case .queen:
            (near, far, fold) = (CGPoint(x: 0.559, y: 0.561), CGPoint(x: 0.578, y: 0.603), 0.24)
        }
        return [("near", near), ("far", far)].map { side, root in
            Wing(texture: character("\(look.imageName)-wing-\(side)"), root: root, drop: asleep ? drop : 0, fold: fold,
                 isInFront: side == "near" && !isBehind, stroke: stroke)
        }
    }

    static func bee(_ look: BeeLook, asleep: Bool = false) -> SKTexture {
        character(asleep ? look.asleepImageName : look.bodyImageName)
    }
    /// Striking: the Undertaker's bare hands at a rock or a ruin go up and come down; the Builder's
    /// usual picture has the mallet up already, for when she is at work. Nobody else does it.
    static func striking(_ look: BeeLook, _ pose: BeeNode.RockPose) -> SKTexture? {
        switch (look, pose) {
        case (.undertaker, _), (.builder, .swing): return character("\(look.imageName)-\(pose.rawValue)")
        default: return nil
        }
    }
    static let waspWingRoot = CGPoint(x: 0.414, y: 0.511)
    static var wasp: SKTexture { character("wasp-body") }
    static var waspWings: SKTexture { character("wasp-wings") }

    /// A picture that is shown much smaller than it is, so it needs mipmaps to stay clean.
    private static func character(_ name: String) -> SKTexture {
        if let ready = cache[name] { return ready }
        let texture = SKTexture(image: UIImage(named: name) ?? UIImage())
        texture.usesMipmaps = true
        cache[name] = texture
        return texture
    }

    static func drop(_ load: BeeLoad) -> SKTexture {
        cached("hive-drop-\(load.rawValue)") { draw(CGSize(width: 16, height: 18)) { HiveLoadArt(brush: $0).draw(load) } }
    }

    // MARK: Effects

    /// A soft white spot. Sprites tint it.
    static var glow: SKTexture {
        cached("hive-glow") {
            draw(CGSize(width: 64, height: 64)) { $0.glow(CGRect(x: 0, y: 0, width: 64, height: 64), HiveInk(1, 1, 1)) }
        }
    }
    /// A puff of dust, for the scuffle with the wasps.
    static var puff: SKTexture {
        cached("hive-puff") {
            draw(CGSize(width: 48, height: 48)) { brush in
                for (x, y, w) in [(17.0, 27.0, 26.0), (31.0, 28.0, 24.0), (24.0, 17.0, 26.0)] {
                    let ball = brush.oval(CGPoint(x: CGFloat(x), y: CGFloat(y)), CGFloat(w), CGFloat(w))
                    brush.shade(ball, HiveInk(1, 0.98, 0.90), HiveInk(0.93, 0.84, 0.66))
                }
            }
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
        let final = UIImage(named: name) ?? fallback.flatMap { UIImage(named: $0) }
        let texture = SKTexture(image: final ?? make())
        // Rendered pictures have fine detail that would shimmer when the hive is seen from far away.
        texture.usesMipmaps = final != nil
        cache[name] = texture
        return texture
    }

    private static func draw(_ size: CGSize, _ body: (HiveBrush) -> Void) -> UIImage {
        UIGraphicsImageRenderer(size: size).image { body(HiveBrush(cg: $0.cgContext)) }
    }

    private static func onCanvas(_ canvas: Canvas, _ body: (HiveStructureArt) -> Void) -> UIImage {
        draw(canvas.size) { brush in
            brush.cg.translateBy(x: canvas.size.width * canvas.anchor.x, y: canvas.size.height * (1 - canvas.anchor.y))
            body(HiveStructureArt(brush: brush))
        }
    }

    // MARK: Collecting

    /// Honey or pollen on its own, for bubbles and for the pieces that fly to the bars.
    static func harvestIcon(_ what: Harvest) -> SKTexture {
        cached("collect-icon-\(what.rawValue)") {
            draw(CGSize(width: 48, height: 48)) { brush in
                brush.cg.translateBy(x: 24, y: 24)
                drawHarvest(what, with: brush, gray: false)
            }
        }
    }

    /// The bubble over a chamber with something to collect: a pale plate with a tail, and the
    /// thing itself. Red-rimmed when the chamber is full, gray while the stores have no room.
    static func bubble(_ what: Harvest, isFull: Bool, isBlocked: Bool) -> SKTexture {
        let size = CollectBubble.size
        return cached("collect-bubble-\(what.rawValue)-\(isFull ? 1 : 0)\(isBlocked ? 1 : 0)") {
            draw(CGSize(width: size.width * 2, height: size.height * 2)) { brush in
                brush.cg.scaleBy(x: 2, y: 2)
                let plate = CGMutablePath()
                plate.addRoundedRect(in: CGRect(x: 3, y: 3, width: size.width - 6, height: size.width - 6), cornerWidth: 15, cornerHeight: 15)
                let tail = CGMutablePath()
                tail.move(to: CGPoint(x: size.width / 2 - 9, y: size.width - 5))
                tail.addLine(to: CGPoint(x: size.width / 2, y: size.height - 2))
                tail.addLine(to: CGPoint(x: size.width / 2 + 9, y: size.width - 5))
                tail.closeSubpath()
                let rim: HiveInk = isBlocked ? HiveInk(0.36, 0.33, 0.30) : isFull ? HiveInk(0.84, 0.20, 0.14) : .ink
                let face: HiveInk = isBlocked ? HiveInk(0.80, 0.78, 0.74) : HiveInk(1.0, 0.98, 0.90)
                for shape in [tail, plate] { brush.stroke(shape, rim, isFull && !isBlocked ? 6 : 5) }
                brush.fill(tail, face.darker(0.08))
                brush.shade(plate, face, face.darker(0.10))
                brush.cg.translateBy(x: size.width / 2, y: size.width / 2)
                brush.cg.scaleBy(x: 0.86, y: 0.86)
                drawHarvest(what, with: brush, gray: isBlocked)
            }
        }
    }

    /// Drawn around the origin, about 40 points across.
    private static func drawHarvest(_ what: Harvest, with brush: HiveBrush, gray: Bool) {
        func tone(_ ink: HiveInk) -> HiveInk {
            guard gray else { return ink }
            let v = ink.r * 0.4 + ink.g * 0.45 + ink.b * 0.15
            return HiveInk(v, v * 0.97, v * 0.92, ink.a)
        }
        switch what {
        case .honey:
            // A capped cell of honey: a fat hexagon with a shine.
            let points = (0..<6).map { i -> CGPoint in
                let angle = (CGFloat(i) * 60 + 30) * .pi / 180
                return CGPoint(x: 19 * cos(angle), y: 19 * sin(angle))
            }
            let cell = brush.polygon(points)
            brush.shade(cell, tone(HiveInk(1.0, 0.76, 0.18)), tone(HiveInk(0.93, 0.52, 0.06)))
            brush.stroke(cell, tone(HiveInk(0.45, 0.22, 0.03)), 3)
            brush.fill(brush.oval(CGPoint(x: -6, y: -8), 11, 6), HiveInk(1, 1, 1, 0.75))
        case .pollen:
            // Three balls of pollen, as a forager carries them.
            for (x, y, w) in [(-9.0, 7.0, 20.0), (10.0, 6.0, 19.0), (0.0, -9.0, 21.0)] {
                let ball = brush.oval(CGPoint(x: CGFloat(x), y: CGFloat(y)), CGFloat(w), CGFloat(w))
                brush.shade(ball, tone(HiveInk(1.0, 0.90, 0.30)), tone(HiveInk(0.96, 0.66, 0.10)))
                brush.stroke(ball, tone(HiveInk(0.50, 0.30, 0.04)), 2.4)
                brush.fill(brush.oval(CGPoint(x: CGFloat(x) - 4, y: CGFloat(y) - 5), 7, 4), HiveInk(1, 1, 1, 0.7))
            }
        }
    }
}
