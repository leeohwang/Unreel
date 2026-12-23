import SpriteKit
import UIKit

/// One structure on the ground: an empty plot, or the building, with scaffolding while work goes on.
final class StructureNode: SKNode {
    let kind: StructureKind
    private(set) var level = -1
    private(set) var isWorkedOn = false

    init(kind: StructureKind) {
        self.kind = kind
        super.init()
    }

    required init?(coder aDecoder: NSCoder) { fatalError("StructureNode is only made in code") }

    /// How far the picture rises above the middle of the base.
    var topHeight: CGFloat {
        let own = HiveStructureArt.height(kind, level: level)
        return isWorkedOn ? max(own, scaffoldHeight + 10) : own
    }

    private var scaffoldHeight: CGFloat { max(70, HiveStructureArt.height(kind, level: max(level, 1)) * 0.62) }

    func show(level newLevel: Int, isWorkedOn newWork: Bool) {
        guard newLevel != level || newWork != isWorkedOn else { return }
        level = newLevel
        isWorkedOn = newWork
        removeAllChildren()
        if level > 0 {
            addChild(StructureNode.sprite(HiveTextures.structure(kind, level: level)))
        } else {
            addChild(StructureNode.sprite(HiveTextures.plot))
            if !isWorkedOn {
                let sign = StructureNode.sprite(HiveTextures.plusSign)
                sign.zPosition = 0.01
                addChild(sign)
            }
        }
        if isWorkedOn {
            let scaffold = StructureNode.sprite(HiveTextures.scaffold(height: scaffoldHeight))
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

    /// A picture on the shared canvas, standing on the middle of its base. Final art
    /// in another size is fitted to the canvas width.
    static func sprite(_ texture: SKTexture) -> SKSpriteNode {
        let sprite = SKSpriteNode(texture: texture)
        let size = texture.size()
        let width = HiveTextures.canvas.width
        sprite.size = CGSize(width: width, height: width * size.height / max(size.width, 1))
        sprite.anchorPoint = HiveTextures.anchor
        return sprite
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
        plate.removeAllActions()
        if animated {
            plate.run(SKAction.fadeAlpha(to: shows ? 1 : 0, duration: 0.2))
        } else {
            plate.alpha = shows ? 1 : 0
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
