import SpriteKit
import UIKit

// What is still to come, on the comb itself:
//
// - Empty plots where the hive's missing chambers would stand: the foundations with a faint
//   picture of the chamber over them, and what it takes to get it (a price in honey, or a
//   lock with the Queen's Chamber level). A tap starts building it there.
// - "z z z" over the Wax Works while a builder team has nothing to do.
// - Wasp scouts that circle the hive once wasps have been sighted, more of them as the raid nears.
//
// It only draws. What comes next is worked out in Core/Next.swift.

/// One empty plot.
final class PlotNode: SKNode {
    let plot: OpenPlot
    let label = SKNode()

    init(plot: OpenPlot, hasHoney: Bool) {
        self.plot = plot
        super.init()
        let isLocked = plot.opensAt != nil
        let canvas = HiveTextures.canvas(plot.kind)
        let site = StructureNode.sprite(HiveTextures.site(plot.kind), on: canvas)
        site.alpha = isLocked ? 0.55 : 0.85
        addChild(site)
        // What will stand here: a dark shape while it is locked, a pale picture once it can be built.
        let dream = StructureNode.sprite(HiveTextures.structure(plot.kind, level: 1), on: canvas)
        dream.zPosition = 0.01
        dream.alpha = isLocked ? 0.34 : 0.5
        if isLocked {
            dream.color = HiveInk.ink.ui
            dream.colorBlendFactor = 0.9
        }
        addChild(dream)

        let text = SKLabelNode(fontNamed: "AvenirNext-Heavy")
        text.text = isLocked ? "\(plot.opensAt ?? 0)" : "\(Int(plot.honey))"
        text.fontSize = 14
        text.fontColor = isLocked || hasHoney ? .white : UIColor(red: 1, green: 0.62, blue: 0.55, alpha: 1)
        text.verticalAlignmentMode = .center
        text.horizontalAlignmentMode = .left
        text.zPosition = 2
        let icon = SKSpriteNode(texture: isLocked ? PlotNode.lock : HiveTextures.harvestIcon(.honey), size: CGSize(width: 18, height: 18))
        icon.zPosition = 2
        let width = icon.size.width + 4 + text.frame.width
        icon.position.x = -width / 2 + icon.size.width / 2
        text.position.x = -width / 2 + icon.size.width + 4
        let back = SKShapeNode(rectOf: CGSize(width: width + 16, height: 24), cornerRadius: 12)
        back.fillColor = HiveInk.ink.alpha(0.78).ui
        back.strokeColor = .clear
        back.zPosition = 1
        for part in [back, icon, text] as [SKNode] { label.addChild(part) }
    }

    required init?(coder aDecoder: NSCoder) { fatalError("PlotNode is only made in code") }

    /// A white padlock.
    private static let lock: SKTexture = {
        let side: CGFloat = 54
        let image = UIGraphicsImageRenderer(size: CGSize(width: side, height: side)).image { _ in
            let shape = UIImage(systemName: "lock.fill", withConfiguration: UIImage.SymbolConfiguration(pointSize: 40, weight: .black))?
                .withTintColor(.white, renderingMode: .alwaysOriginal)
            guard let shape else { return }
            shape.draw(at: CGPoint(x: (side - shape.size.width) / 2, y: (side - shape.size.height) / 2))
        }
        return SKTexture(image: image)
    }()
}

extension HiveScene {
    /// Brings the plots, the dozing builders and the wasp scouts up to date.
    func showNext(_ new: HiveSnapshot, before old: HiveSnapshot?) {
        if old?.plots != new.plots || old?.canPayPlots != new.canPayPlots { showPlots(new) }
        showDozing(new, changed: old?.hasIdleBuilders != new.hasIdleBuilders || old?.reduceMotion != new.reduceMotion)
        if old?.waspScouts != new.waspScouts || old?.reduceMotion != new.reduceMotion { showWaspScouts(new) }
    }

    // MARK: Plots

    private func showPlots(_ new: HiveSnapshot) {
        for node in plots {
            node.label.removeFromParent()
            node.removeFromParent()
        }
        plots = zip(new.plots, new.canPayPlots).map { plot, canPay in
            let node = PlotNode(plot: plot, hasHoney: canPay)
            let middle = HiveLayout.point(plot.kind, at: plot.at)
            node.position = middle
            node.zPosition = HiveLayout.depth(middle.y)
            stage.addChild(node)
            node.label.position = CGPoint(x: middle.x, y: middle.y - HiveLayout.front(plot.kind) * 0.45)
            node.label.setScale(tagScale)
            tags.addChild(node.label)
            return node
        }
    }

    /// The plot on the cell at a point of the world.
    func plot(at p: CGPoint) -> OpenPlot? {
        let hex = HiveLayout.hex(at: p)
        return plots.first { node in Balance.footprint(node.plot.kind).contains { $0 + node.plot.at == hex } }?.plot
    }

    // MARK: Builders with nothing to do

    private func showDozing(_ new: HiveSnapshot, changed: Bool) {
        guard new.hasIdleBuilders, let works = figures.values.first(where: { $0.kind == .waxWorks }) else {
            dozing?.removeFromParent()
            dozing = nil
            return
        }
        let node: SKNode
        if let ready = dozing, !changed {
            node = ready
        } else {
            dozing?.removeFromParent()
            node = makeDozing(moving: !new.reduceMotion)
            tags.addChild(node)
            dozing = node
        }
        node.setScale(tagScale)
        node.position = CGPoint(x: works.middle.x + 18, y: works.middle.y + works.node.topHeight - 6)
        node.isHidden = works.isLifted
    }

    private func makeDozing(moving: Bool) -> SKNode {
        let node = SKNode()
        for i in 0..<3 {
            let z = SKNode()
            // Dark behind, white in front: readable over the comb and over the roof.
            for (offset, color) in [(CGPoint(x: 1.2, y: -1.4), HiveInk.ink.ui), (.zero, UIColor.white)] {
                let letter = SKLabelNode(fontNamed: "AvenirNext-Heavy")
                letter.text = "z"
                letter.fontSize = 15 + CGFloat(i) * 4
                letter.fontColor = color
                letter.position = offset
                letter.zPosition = color == .white ? 1 : 0
                z.addChild(letter)
            }
            let spot = CGPoint(x: CGFloat(i) * 11, y: CGFloat(i) * 13)
            z.position = spot
            node.addChild(z)
            guard moving else { continue }
            z.alpha = 0
            let wait = SKAction.wait(forDuration: Double(i) * 0.5)
            let rest = SKAction.wait(forDuration: Double(2 - i) * 0.5 + 0.6)
            z.run(SKAction.sequence([wait, SKAction.repeatForever(SKAction.sequence([
                SKAction.move(to: spot, duration: 0),
                SKAction.group([SKAction.fadeIn(withDuration: 0.35), SKAction.moveBy(x: 2, y: 6, duration: 1.3)]),
                SKAction.fadeOut(withDuration: 0.4),
                rest, wait,
            ]))]))
        }
        return node
    }

    // MARK: Wasps on the lookout

    private func showWaspScouts(_ new: HiveSnapshot) {
        for wasp in waspScouts { wasp.removeFromParent() }
        waspScouts = []
        for i in 0..<new.waspScouts {
            let wasp = WaspNode(altitude: 96)
            stage.addChild(wasp)
            waspScouts.append(wasp)
            let start = CGFloat(i) / CGFloat(max(new.waspScouts, 1)) * 2 * .pi + 0.6
            guard !new.reduceMotion else {
                stand(wasp, at: start)
                continue
            }
            wasp.buzz()
            // Slow rounds outside the chambers, each at its own pace.
            let round = 24 + Double(i) * 5
            wasp.run(SKAction.repeatForever(SKAction.customAction(withDuration: round) { [weak self] node, time in
                guard let self, let wasp = node as? WaspNode else { return }
                self.stand(wasp, at: start + time / CGFloat(round) * 2 * .pi)
            }))
        }
    }

    private func stand(_ wasp: WaspNode, at angle: CGFloat) {
        let heart = figures.values.first { $0.kind == .queensChamber }?.middle ?? .zero
        let spot = CGPoint(x: heart.x + cos(angle) * 390, y: heart.y + sin(angle) * 215)
        // The way it is flying: left over the top of the round, right along the bottom.
        wasp.face(-sin(angle) * 10)
        wasp.position = spot
        wasp.zPosition = HiveLayout.depth(spot.y)
    }

    /// The labels here keep their size on screen, like the others.
    func scaleNext(_ scale: CGFloat) {
        for node in plots { node.label.setScale(scale) }
        dozing?.setScale(scale)
    }
}
