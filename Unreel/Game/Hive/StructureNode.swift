import SpriteKit
import UIKit

/// The picture of one structure: the building, or its foundations, with scaffolding while work goes on.
final class StructureNode: SKNode {
    let kind: StructureKind
    /// Which decoration it is, or which neighbors a wall piece joins.
    private(set) var variant: Int
    private(set) var level = -1
    private(set) var isWorkedOn = false

    init(kind: StructureKind, variant: Int = 0) {
        self.kind = kind
        self.variant = variant
        super.init()
    }

    required init?(coder aDecoder: NSCoder) { fatalError("StructureNode is only made in code") }

    /// How far the picture rises above the middle of the base.
    var topHeight: CGFloat {
        let own = HiveStructureArt.height(kind, level: level) * HiveLayout.emphasis(kind)
        return isWorkedOn ? max(own, scaffoldHeight + 10) : own
    }

    private var scaffoldHeight: CGFloat {
        max(70 * HiveLayout.artScale(kind), HiveStructureArt.height(kind, level: max(level, 1)) * 0.62)
    }

    func show(level newLevel: Int, isWorkedOn newWork: Bool, variant newVariant: Int) {
        guard newLevel != level || newWork != isWorkedOn || newVariant != variant else { return }
        level = newLevel
        isWorkedOn = newWork
        variant = newVariant
        removeAllChildren()
        let canvas = HiveTextures.canvas(kind)
        let texture: SKTexture
        if level > 0 {
            texture = HiveTextures.structure(kind, level: level, variant: variant)
        } else if variant == 1, let ruin = HiveTextures.ruin(kind) {
            // An old chamber under repair looks like its ruins until it is done.
            texture = ruin
        } else {
            texture = HiveTextures.site(kind)
        }
        let picture = StructureNode.sprite(texture, on: canvas)
        picture.setScale(HiveLayout.emphasis(kind))
        addChild(picture)
        if isWorkedOn {
            let scaffold = StructureNode.sprite(HiveTextures.scaffold(kind, height: scaffoldHeight), on: canvas)
            scaffold.zPosition = 0.02
            addChild(scaffold)
        }
    }

    /// A little squash and stretch, for taps and for finished work.
    func bounce(big: Bool) {
        removeAllActions()
        setScale(1)
        let size: CGFloat = big ? 1.14 : 1.05
        let grow = SKAction.scaleX(to: 2 - size, y: size, duration: big ? 0.18 : 0.09)
        let back = SKAction.scaleX(to: size * 0.98, y: 2 - size, duration: big ? 0.16 : 0.09)
        let rest = SKAction.scale(to: 1, duration: big ? 0.2 : 0.1)
        for step in [grow, back, rest] { step.timingMode = .easeInEaseOut }
        run(SKAction.sequence([grow, back, rest]))
    }

    /// A picture standing on the middle of its base. Final art in another size is
    /// fitted to the canvas width.
    static func sprite(_ texture: SKTexture, on canvas: HiveTextures.Canvas) -> SKSpriteNode {
        let sprite = SKSpriteNode(texture: texture)
        let size = texture.size()
        let width = canvas.size.width
        sprite.size = CGSize(width: width, height: width * size.height / max(size.width, 1))
        sprite.anchorPoint = canvas.anchor
        return sprite
    }
}

/// A structure in the world with everything that belongs to it on other layers.
@MainActor
final class StructureFigure {
    let kind: StructureKind
    let node: StructureNode
    let shade: SKSpriteNode
    /// The cells it stands on, a shade lighter than the floor, so each chamber has its own plot.
    let plot: FootprintMark?
    /// Chambers have a level badge and a light at night; walls and decorations have neither.
    let tag: StructureTag?
    let light: SKSpriteNode?
    var bar: BuildBar?
    var at: Hex

    init(kind: StructureKind, node: StructureNode, shade: SKSpriteNode, plot: FootprintMark?, tag: StructureTag?, light: SKSpriteNode?, at: Hex) {
        self.kind = kind
        self.plot = plot
        self.node = node
        self.shade = shade
        self.tag = tag
        self.light = light
        self.at = at
    }

    static let plotColor = UIColor(red: 1.0, green: 0.90, blue: 0.62, alpha: 1)

    /// The middle of its base.
    var middle: CGPoint { node.position }

    func stand(at hex: Hex) {
        at = hex
        let p = HiveLayout.point(kind, at: hex)
        node.position = p
        node.zPosition = HiveLayout.depth(p.y)
        shade.position = CGPoint(x: p.x + 9, y: p.y - 6)
        plot?.show(kind, at: hex, color: StructureFigure.plotColor)
        tag?.position = CGPoint(x: p.x, y: p.y - HiveLayout.front(kind))
        light?.position = CGPoint(x: p.x, y: p.y + 14)
        placeBar()
    }

    func placeBar() {
        bar?.position = CGPoint(x: node.position.x, y: node.position.y + node.topHeight + 26)
    }

    /// Out of sight while the player carries it to another place.
    var isLifted = false {
        didSet {
            for part in [node, shade, plot, tag, light, bar] as [SKNode?] { part?.isHidden = isLifted }
        }
    }

    func remove() {
        for part in [shade, plot, tag, light, bar] as [SKNode?] { part?.removeFromParent() }
        node.removeAllActions()
        node.run(SKAction.sequence([SKAction.fadeOut(withDuration: 0.25), SKAction.removeFromParent()]))
    }
}

/// A twig, pebble, leaf, rock or ruin, and its progress bar while builders clear it.
@MainActor
final class TwigFigure {
    let node: SKSpriteNode
    /// Under rocks and ruins only; the small ones are too low to cast one.
    let shade: SKSpriteNode?
    var bar: BuildBar?
    let at: Hex
    let look: Int
    let cells: Set<Hex>

    var isRuin: Bool { Balance.ruins[look] != nil }
    /// Rocks and ruins.
    var isBig: Bool { look >= 3 }
    /// How far the picture rises above the middle of its cells.
    var topHeight: CGFloat { HiveStructureArt.obstacleHeight(look) }
    /// From the middle to the left or right edge of its cells.
    let halfWidth: CGFloat
    /// The middle of its cells. The picture itself may be shuddering.
    let middle: CGPoint

    init(_ twig: HiveSnapshot.Twig) {
        at = twig.at
        look = twig.look
        cells = Set(twig.cells)
        let points = twig.cells.map { HiveLayout.point($0) }
        let n = CGFloat(max(points.count, 1))
        let middle = CGPoint(x: points.reduce(0) { $0 + $1.x } / n, y: points.reduce(0) { $0 + $1.y } / n)
        self.middle = middle
        halfWidth = (points.map { abs($0.x - middle.x) }.max() ?? 0) + HiveLayout.cellWidth / 2
        node = StructureNode.sprite(HiveTextures.obstacle(twig.look), on: HiveTextures.canvas(cells: twig.cells.count))
        node.position = middle
        node.zPosition = HiveLayout.depth(middle.y)
        if twig.isBig {
            let width = halfWidth * 2.3
            let shade = SKSpriteNode(texture: HiveTextures.shadow, size: CGSize(width: width, height: width * 0.6))
            shade.position = CGPoint(x: middle.x + 8, y: middle.y - 6)
            self.shade = shade
        } else {
            shade = nil
            // Small and quiet: something to tidy up one day, not something to look at.
            node.setScale(0.86)
            node.alpha = 0.82
        }
    }

    func placeBar() {
        bar?.position = CGPoint(x: middle.x, y: middle.y + (isBig ? topHeight + 26 : 62))
    }

    /// A blow makes it tremble, and it settles right where it was.
    func shudder(_ way: CGFloat) {
        node.removeAction(forKey: "shudder")
        node.position = middle
        let far: CGFloat = isBig ? 2.2 : 4
        node.run(SKAction.sequence([
            SKAction.moveBy(x: way * far, y: 0, duration: 0.04), SKAction.moveBy(x: -way * far * 1.6, y: 0, duration: 0.06),
            SKAction.move(to: middle, duration: 0.07),
        ]), withKey: "shudder")
    }

    func vanish() {
        for part in [node, shade, bar] as [SKNode?] { part?.removeFromParent() }
    }

    func remove() {
        bar?.removeFromParent()
        shade?.run(SKAction.sequence([SKAction.fadeOut(withDuration: 0.3), SKAction.removeFromParent()]))
        node.run(SKAction.sequence([
            SKAction.group([SKAction.fadeOut(withDuration: 0.3), SKAction.scale(to: 0.4, duration: 0.3)]),
            SKAction.removeFromParent(),
        ]))
    }
}

/// The cells a structure covers, lit up: gold when it is selected, green or red while it is being placed.
final class FootprintMark: SKNode {
    private let cells: [SKSpriteNode]
    /// Larger than 1 makes the cells run together into a glow around the structure.
    var cellScale: CGFloat = 1 {
        didSet { for cell in cells { cell.setScale(cellScale) } }
    }

    override init() {
        cells = (0..<7).map { _ in SKSpriteNode(texture: HiveTextures.cellMark, size: HiveTextures.cellMarkSize) }
        super.init()
        for cell in cells {
            cell.colorBlendFactor = 1
            addChild(cell)
        }
        isHidden = true
    }

    required init?(coder aDecoder: NSCoder) { fatalError("FootprintMark is only made in code") }

    func show(_ kind: StructureKind, at hex: Hex, color: UIColor) {
        let covered = Balance.footprint(kind)
        for (i, cell) in cells.enumerated() {
            cell.isHidden = i >= covered.count
            guard i < covered.count else { continue }
            cell.position = HiveLayout.point(covered[i] + hex)
            cell.color = color
        }
        isHidden = false
    }
}

/// The level badge and name in front of a structure. It lies above the bees and
/// keeps about the same size on screen at any zoom.
final class StructureTag: SKNode {
    private let badge = SKShapeNode(circleOfRadius: 11)
    private let number = SKLabelNode(fontNamed: "AvenirNext-Bold")
    private let plate = SKNode()
    private var showsName = true

    init(name: String) {
        super.init()
        badge.fillColor = HiveInk.ink.ui
        badge.strokeColor = HiveInk.nectar.ui
        badge.lineWidth = 2
        badge.zPosition = 2
        number.fontSize = 13
        number.fontColor = HiveInk.paleWax.ui
        number.verticalAlignmentMode = .center
        number.horizontalAlignmentMode = .center
        number.zPosition = 1
        badge.addChild(number)
        addChild(badge)

        let label = SKLabelNode(fontNamed: "AvenirNext-DemiBold")
        label.text = name
        label.fontSize = 12
        label.fontColor = HiveInk.paleWax.lighter(0.4).ui
        label.verticalAlignmentMode = .center
        label.horizontalAlignmentMode = .center
        label.zPosition = 1
        let back = SKShapeNode(rectOf: CGSize(width: label.frame.width + 20, height: 21), cornerRadius: 10.5)
        back.fillColor = HiveInk.ink.alpha(0.78).ui
        back.strokeColor = .clear
        plate.addChild(back)
        plate.addChild(label)
        plate.position = CGPoint(x: 0, y: -21)
        plate.zPosition = 1
        addChild(plate)
        setShowsName(false, animated: false)
    }

    required init?(coder aDecoder: NSCoder) { fatalError("StructureTag is only made in code") }

    func show(level: Int) {
        number.text = "\(level)"
        badge.isHidden = level == 0
        plate.position.y = level == 0 ? 0 : -21
    }

    func setShowsName(_ shows: Bool, animated: Bool) {
        guard shows != showsName else { return }
        showsName = shows
        // The level badge goes with the name: from the usual distance the space over and
        // around a chamber belongs to what it has for the player to collect.
        removeAction(forKey: "shows")
        if animated {
            run(SKAction.fadeAlpha(to: shows ? 1 : 0, duration: 0.2), withKey: "shows")
        } else {
            alpha = shows ? 1 : 0
        }
    }
}

/// The progress bar and countdown that float over a structure being worked on.
final class BuildBar: SKNode {
    private static let width: CGFloat = 74
    private let filled = SKShapeNode()
    private let time = SKLabelNode(fontNamed: "AvenirNext-Bold")
    private var shownWidth: CGFloat = -1

    init(scale: CGFloat) {
        super.init()
        setScale(scale)
        let back = SKShapeNode(rectOf: CGSize(width: BuildBar.width + 8, height: 32), cornerRadius: 10)
        back.fillColor = HiveInk.ink.alpha(0.78).ui
        back.strokeColor = .clear
        addChild(back)
        let track = SKShapeNode(rectOf: CGSize(width: BuildBar.width - 6, height: 8), cornerRadius: 4)
        track.fillColor = HiveInk(1, 1, 1, 0.22).ui
        track.strokeColor = .clear
        track.position.y = -7
        track.zPosition = 1
        addChild(track)
        filled.fillColor = HiveInk.nectar.ui
        filled.strokeColor = .clear
        filled.position = CGPoint(x: -(BuildBar.width - 6) / 2, y: -11)
        filled.zPosition = 2
        addChild(filled)
        time.fontSize = 12
        time.fontColor = .white
        time.verticalAlignmentMode = .center
        time.horizontalAlignmentMode = .center
        time.position.y = 6
        time.zPosition = 1
        addChild(time)
    }

    required init?(coder aDecoder: NSCoder) { fatalError("BuildBar is only made in code") }

    func show(progress: Double, timeLeft: String) {
        if time.text != timeLeft { time.text = timeLeft }
        let width = max(8, (BuildBar.width - 6) * CGFloat(min(max(progress, 0), 1)))
        guard width != shownWidth else { return }
        shownWidth = width
        filled.path = CGPath(roundedRect: CGRect(x: 0, y: 0, width: width, height: 8), cornerWidth: 4, cornerHeight: 4, transform: nil)
    }
}
