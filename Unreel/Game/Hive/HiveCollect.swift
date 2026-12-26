import SpriteKit
import UIKit

// Collecting, as the player sees it. A chamber with something ready wears a bubble with
// that thing's picture, bobbing over its roof. A tap on the bubble or the chamber carries
// it to the stores: the bubble pops, the amount floats up and a few pieces fly to the
// resource bars. A full chamber's bubble is ringed in red and bounces harder; while the
// stores have no room the bubble is gray and a tap only says so.

/// The bubble over a chamber that has something to collect.
final class CollectBubble: SKNode {
    let what: Harvest
    private(set) var isFull = false
    private(set) var isBlocked = false
    private let plate = SKSpriteNode()
    /// The part that bobs, so the node itself can be moved and scaled freely.
    private let body = SKNode()

    static let size = CGSize(width: 54, height: 62)
    /// The most room it needs above a roof, at the top of its bob.
    static let reach: CGFloat = size.height + 14

    init(what: Harvest) {
        self.what = what
        super.init()
        plate.size = CollectBubble.size
        // The tip of the tail is the node's own position.
        plate.anchorPoint = CGPoint(x: 0.5, y: 0)
        body.addChild(plate)
        addChild(body)
        show(isFull: false, isBlocked: false, force: true)
    }

    required init?(coder aDecoder: NSCoder) { fatalError("CollectBubble is only made in code") }

    func show(isFull newFull: Bool, isBlocked newBlocked: Bool, force: Bool = false) {
        guard force || newFull != isFull || newBlocked != isBlocked else { return }
        isFull = newFull
        isBlocked = newBlocked
        plate.texture = HiveTextures.bubble(what, isFull: isFull, isBlocked: isBlocked)
    }

    /// Bobs gently; harder when the chamber is full. Stands still with Reduce Motion.
    func bob(_ moving: Bool) {
        body.removeAllActions()
        body.position = .zero
        body.setScale(1)
        guard moving else { return }
        let height: CGFloat = isFull && !isBlocked ? 11 : 6
        let time = isFull && !isBlocked ? 0.38 : 0.7
        let up = SKAction.moveBy(x: 0, y: height, duration: time)
        up.timingMode = .easeOut
        let down = SKAction.moveBy(x: 0, y: -height, duration: time)
        down.timingMode = .easeIn
        body.run(SKAction.repeatForever(SKAction.sequence([up, down])))
    }

    func appear(animated: Bool) {
        guard animated else { return }
        body.setScale(0.2)
        let pop = SKAction.sequence([SKAction.scale(to: 1.15, duration: 0.18), SKAction.scale(to: 1, duration: 0.1)])
        body.run(pop)
    }

    func pop() {
        body.removeAllActions()
        run(SKAction.sequence([
            SKAction.group([SKAction.scale(by: 1.5, duration: 0.16), SKAction.fadeOut(withDuration: 0.16)]),
            SKAction.removeFromParent(),
        ]))
    }
}

extension HiveScene {
    /// The chambers that show a bubble for `what`.
    private func holders(of what: Harvest, in snapshot: HiveSnapshot) -> [HiveSnapshot.Item] {
        snapshot.built(what.chamber)
    }

    /// Brings the bubbles up to date with what is waiting.
    func showBubbles(_ new: HiveSnapshot, animated: Bool) {
        var wanted: [UUID: HiveSnapshot.Waiting] = [:]
        for waiting in new.harvests {
            for item in holders(of: waiting.what, in: new) { wanted[item.id] = waiting }
        }
        for (id, bubble) in bubbles where wanted[id]?.what != bubble.what || figures[id] == nil {
            bubbles[id] = nil
            if animated { bubble.pop() } else { bubble.removeFromParent() }
        }
        let moving = !new.reduceMotion
        for (id, waiting) in wanted {
            guard let figure = figures[id] else { continue }
            let bubble: CollectBubble
            if let ready = bubbles[id] {
                bubble = ready
                let changed = ready.isFull != waiting.isFull || ready.isBlocked != waiting.isBlocked
                ready.show(isFull: waiting.isFull, isBlocked: waiting.isBlocked)
                if changed { ready.bob(moving) }
            } else {
                bubble = CollectBubble(what: waiting.what)
                bubble.show(isFull: waiting.isFull, isBlocked: waiting.isBlocked)
                bubble.setScale(tagScale)
                bubble.zPosition = 5
                tags.addChild(bubble)
                bubbles[id] = bubble
                bubble.bob(moving)
                bubble.appear(animated: animated && moving)
            }
            // Above the roof, and above the countdown while builders are at work. The Queen's
            // Chamber is too tall for both on one screen, so there it hangs in front of the roof.
            let lift: CGFloat
            if figure.bar == nil {
                lift = 8
            } else if figure.kind == .queensChamber {
                lift = 4 - CollectBubble.size.height * tagScale
            } else {
                lift = 8 + 40 * tagScale
            }
            bubble.position = CGPoint(x: figure.middle.x, y: figure.middle.y + figure.node.topHeight + lift)
            bubble.isHidden = figure.isLifted || placement != nil
        }
    }

    /// The bubble under a point of the world, with a finger's width around it.
    func bubble(at p: CGPoint) -> (Harvest, UUID)? {
        for (id, bubble) in bubbles where !bubble.isHidden {
            let half = CollectBubble.size.width / 2 * bubble.xScale + 8
            let height = CollectBubble.size.height * bubble.yScale + 14
            if abs(p.x - bubble.position.x) < half, p.y > bubble.position.y - 6, p.y < bubble.position.y + height {
                return (bubble.what, id)
            }
        }
        return nil
    }

    /// The top of a chamber's bubble, for an arrow to point at.
    func bubbleTop(of what: Harvest) -> CGPoint? {
        guard let bubble = bubbles.values.filter({ $0.what == what && !$0.isHidden }).min(by: { $0.position.x < $1.position.x }) else { return nil }
        return CGPoint(x: bubble.position.x, y: bubble.position.y + CollectBubble.size.height * bubble.yScale + 6)
    }

    /// The player collected `amount` of `what` by tapping chamber `id`.
    func collected(_ what: Harvest, amount: Double, from id: UUID) {
        let still = snapshot?.reduceMotion == true
        for (holder, bubble) in bubbles where bubble.what == what {
            guard let figure = figures[holder] else { continue }
            let top = CGPoint(x: figure.middle.x, y: figure.middle.y + figure.node.topHeight)
            if !still {
                figure.node.bounce(big: false)
                sparkle(at: CGPoint(x: top.x, y: top.y + 20), reach: 46, count: 8)
                fly(what, from: CGPoint(x: bubble.position.x, y: bubble.position.y + 30 * bubble.yScale))
            }
        }
        guard let figure = figures[id] else { return }
        floatCollected(what, amount: amount, over: figure)
    }

    /// The stores are full: the bubble shakes its head.
    func refuse(_ id: UUID) {
        guard let bubble = bubbles[id], snapshot?.reduceMotion != true else { return }
        let left = SKAction.moveBy(x: -7, y: 0, duration: 0.05)
        let right = SKAction.moveBy(x: 14, y: 0, duration: 0.1)
        bubble.run(SKAction.sequence([left, right, right.reversed(), right, left]))
    }

    private func floatCollected(_ what: Harvest, amount: Double, over figure: StructureFigure) {
        let label = SKLabelNode(fontNamed: "AvenirNext-Heavy")
        label.text = "+\(Int(amount.rounded(.down)).formatted())"
        label.fontSize = 24
        label.fontColor = .white
        label.verticalAlignmentMode = .center
        label.horizontalAlignmentMode = .center
        label.position = CGPoint(x: 12, y: 0)
        let icon = SKSpriteNode(texture: HiveTextures.harvestIcon(what), size: CGSize(width: 24, height: 24))
        icon.position = CGPoint(x: -label.frame.width / 2 - 4, y: 0)
        let back = SKShapeNode(rectOf: CGSize(width: label.frame.width + 56, height: 34), cornerRadius: 17)
        back.fillColor = HiveInk.ink.alpha(0.82).ui
        back.strokeColor = .clear
        back.zPosition = -1
        let group = SKNode()
        group.addChild(back)
        group.addChild(label)
        group.addChild(icon)
        group.setScale(tagScale)
        group.position = CGPoint(x: figure.middle.x, y: figure.middle.y + figure.node.topHeight + 30)
        group.zPosition = 10
        let still = snapshot?.reduceMotion == true
        // Not off the top of the screen, as it would over a tall Queen's Chamber.
        let room = eye.position.y + size.height / 2 * eye.xScale - group.position.y - 26 * tagScale
        let height = min(70 * tagScale, max(0, room))
        let rise = still ? SKAction.wait(forDuration: 1.4) : SKAction.moveBy(x: 0, y: height, duration: 1.4)
        rise.timingMode = .easeOut
        group.run(SKAction.sequence([rise, SKAction.fadeOut(withDuration: 0.4), SKAction.removeFromParent()]))
        tags.addChild(group)
    }

    /// A few pieces fly from the chamber to the resource bars in the top right corner.
    private func fly(_ what: Harvest, from p: CGPoint) {
        // Children of the camera stay the same size on screen whatever the zoom.
        let start = eye.convert(p, from: self)
        let row: CGFloat = what == .honey ? 1 : 2
        let end = CGPoint(x: size.width / 2 - insets.right + 72, y: size.height / 2 - insets.top - 16 - row * 29)
        for i in 0..<6 {
            let piece = SKSpriteNode(texture: HiveTextures.harvestIcon(what), size: CGSize(width: 22, height: 22))
            piece.position = start
            piece.zPosition = 900
            piece.setScale(0.4)
            let spread = CGPoint(x: start.x + CGFloat.random(in: -44...44), y: start.y + CGFloat.random(in: 10...54))
            let out = SKAction.group([SKAction.move(to: spread, duration: 0.22), SKAction.scale(to: 1.1, duration: 0.22)])
            out.timingMode = .easeOut
            let home = SKAction.group([SKAction.move(to: end, duration: 0.5), SKAction.scale(to: 0.7, duration: 0.5)])
            home.timingMode = .easeIn
            piece.run(SKAction.sequence([SKAction.wait(forDuration: Double(i) * 0.05), out, home,
                                         SKAction.fadeOut(withDuration: 0.08), SKAction.removeFromParent()]))
            eye.addChild(piece)
        }
    }
}
