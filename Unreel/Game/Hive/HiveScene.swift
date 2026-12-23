import SpriteKit
import UIKit

/// Everything the scene needs to draw, copied out of the game state by SwiftUI.
struct HiveSnapshot: Equatable {
    struct Cell: Equatable {
        var level: Int
        /// 0...1 while being built or upgraded, otherwise nil.
        var progress: Double?
    }

    var cells: [StructureKind: Cell]
    var bees: Int
    var trips: [UUID]
    var foragersWaiting: Bool
    var isAsleep: Bool
    /// The backdrop is dark (dark mode or night), so outlines need to be light.
    var isDark: Bool
    var reduceMotion: Bool
}

/// The cutaway of the hive. It only draws: taps are handled by SwiftUI buttons laid
/// over it. All movement is SpriteKit actions, so almost nothing is computed per frame.
final class HiveScene: SKScene {
    private static let maxWanderers = 30

    private let combLayer = SKNode()
    private let cellLayer = SKNode()
    private let beeLayer = SKNode()
    private let flightLayer = SKNode()
    private let waitingLayer = SKNode()
    private var cellNodes: [StructureKind: HiveCellNode] = [:]
    private var wanderers: [SKSpriteNode] = []
    private var sleepLabel: SKLabelNode?

    private var snapshot: HiveSnapshot?
    private var metrics: HiveMetrics?
    /// Forager groups to fly in once the scene has a size.
    private var pendingArrivals = 0

    /// Whether the hive is in front of the user. The bees stand still while it isn't.
    var isShowing = false {
        didSet { if isShowing { isPaused = false } }
    }

    override init(size: CGSize) {
        super.init(size: size)
        setUp()
    }

    required init?(coder aDecoder: NSCoder) {
        super.init(coder: aDecoder)
        setUp()
    }

    private func setUp() {
        scaleMode = .resizeFill
        backgroundColor = .clear
        isUserInteractionEnabled = false
        let layers = [combLayer, cellLayer, beeLayer, waitingLayer, flightLayer]
        for (i, layer) in layers.enumerated() {
            layer.zPosition = CGFloat(i * 20)
            addChild(layer)
        }
    }

    /// Pausing happens here, and not when `isShowing` changes, because SpriteKit
    /// unpauses the scene by itself whenever the app comes back to the foreground.
    override func update(_ currentTime: TimeInterval) {
        if !isShowing { isPaused = true }
    }

    // MARK: Input from SwiftUI

    func layOut(size newSize: CGSize) {
        guard newSize.width > 0, newSize.height > 0, metrics?.size != newSize else { return }
        size = newSize
        metrics = HiveMetrics(size: newSize)
        rebuild()
    }

    func apply(_ new: HiveSnapshot) {
        let old = snapshot
        guard new != old else { return }
        snapshot = new
        guard metrics != nil else { return }
        guard let old, old.isDark == new.isDark else {
            rebuild()
            return
        }

        for (kind, cell) in new.cells where old.cells[kind] != cell {
            cellNodes[kind]?.show(cell, isDark: new.isDark)
        }
        if old.isAsleep != new.isAsleep || old.reduceMotion != new.reduceMotion {
            showNight(new.isAsleep, animated: true)
            for bee in wanderers { settle(bee) }
        }
        if old.bees != new.bees { matchWanderers() }
        if old.foragersWaiting != new.foragersWaiting { showWaitingForagers() }

        let started = Set(new.trips).subtracting(old.trips)
        if !started.isEmpty { flyOut(groups: started.count) }
    }

    /// Bees fly in through the entrance to the Nectar Cells.
    func flyHome(groups: Int) {
        guard groups > 0 else { return }
        guard let metrics, snapshot != nil else {
            pendingArrivals += groups
            return
        }
        let door = metrics.scenePoint(HiveLayout.entrance)
        let cells = metrics.scenePoint(HiveLayout.slot(.nectarCells))
        fly(count: min(groups * 3, 12), along: [CGPoint(x: door.x, y: -30), door, cells])
    }

    private func flyOut(groups: Int) {
        guard let metrics else { return }
        let door = metrics.scenePoint(HiveLayout.entrance)
        let start = metrics.scenePoint(HiveLayout.slot(.queensChamber))
        fly(count: min(groups * 3, 12), along: [start, door, CGPoint(x: door.x, y: -30)])
    }

    // MARK: Building the picture

    private func rebuild() {
        guard let metrics, let snapshot else { return }
        for layer in [combLayer, cellLayer, beeLayer, waitingLayer, flightLayer] {
            layer.removeAllChildren()
        }
        cellNodes = [:]
        wanderers = []
        sleepLabel = nil

        drawComb(metrics, isDark: snapshot.isDark)
        drawEntrance(metrics)
        for kind in StructureKind.allCases {
            let node = HiveCellNode(kind: kind, radius: metrics.radius * 0.95)
            node.position = metrics.scenePoint(HiveLayout.slot(kind))
            node.show(snapshot.cells[kind] ?? HiveSnapshot.Cell(level: 0, progress: nil), isDark: snapshot.isDark)
            cellLayer.addChild(node)
            cellNodes[kind] = node
        }
        showNight(snapshot.isAsleep, animated: false)
        matchWanderers()
        showWaitingForagers()

        if pendingArrivals > 0 {
            let groups = pendingArrivals
            pendingArrivals = 0
            flyHome(groups: groups)
        }
    }

    /// Faint empty comb around the chambers, as a single shape.
    private func drawComb(_ metrics: HiveMetrics, isDark: Bool) {
        let used = Set(HiveLayout.slots.values).union([HiveLayout.entrance])
        let bounds = CGRect(origin: .zero, size: metrics.size).insetBy(dx: -metrics.radius, dy: -metrics.radius)
        let path = CGMutablePath()
        for q in -4...4 {
            for r in -8...8 {
                let slot = HexSlot(q: q, r: r)
                let point = metrics.scenePoint(slot)
                guard !used.contains(slot), bounds.contains(point) else { continue }
                path.addPath(HiveLayout.hexPath(center: point, radius: metrics.radius * 0.93))
            }
        }
        let comb = SKShapeNode(path: path)
        let honey = UIColor(Art.Resource.honey.color)
        comb.fillColor = honey.withAlphaComponent(isDark ? 0.05 : 0.08)
        comb.strokeColor = honey.withAlphaComponent(isDark ? 0.14 : 0.22)
        comb.lineWidth = 1.5
        combLayer.addChild(comb)
    }

    private func drawEntrance(_ metrics: HiveMetrics) {
        let r = metrics.radius
        let rim = SKShapeNode(path: HiveLayout.hexPath(radius: r * 0.95))
        rim.position = metrics.scenePoint(HiveLayout.entrance)
        rim.fillColor = UIColor(Art.color(.waxWorks)).withAlphaComponent(0.45)
        rim.strokeColor = UIColor(Art.color(.waxWorks))
        rim.lineWidth = 2
        let hole = SKShapeNode(ellipseOf: CGSize(width: r * 1.0, height: r * 0.62))
        hole.fillColor = UIColor(Art.ink)
        hole.strokeColor = UIColor(Art.Resource.honey.color)
        hole.lineWidth = 3
        hole.zPosition = 1
        rim.addChild(hole)
        cellLayer.addChild(rim)
    }

    // MARK: Night

    private func showNight(_ asleep: Bool, animated: Bool) {
        cellLayer.removeAllActions()
        beeLayer.removeAllActions()
        let duration = animated ? 0.8 : 0
        cellLayer.run(SKAction.fadeAlpha(to: asleep ? 0.45 : 1, duration: duration))
        beeLayer.run(SKAction.fadeAlpha(to: asleep ? 0.6 : 1, duration: duration))

        sleepLabel?.removeFromParent()
        sleepLabel = nil
        guard asleep, let metrics else { return }
        let label = SKLabelNode(text: "z z z")
        label.fontName = "AvenirNext-DemiBold"
        label.fontSize = metrics.radius * 0.3
        label.fontColor = .white
        let queen = metrics.scenePoint(HiveLayout.slot(.queensChamber))
        label.position = CGPoint(x: queen.x + metrics.radius * 0.35, y: queen.y + metrics.radius * 0.45)
        if snapshot?.reduceMotion != true {
            label.run(SKAction.repeatForever(SKAction.sequence([
                SKAction.fadeAlpha(to: 0.25, duration: 1.8),
                SKAction.fadeAlpha(to: 1, duration: 1.8),
            ])))
        }
        flightLayer.addChild(label)
        sleepLabel = label
    }

    // MARK: Bees

    private func matchWanderers() {
        guard let snapshot, let metrics else { return }
        let wanted = min(max(0, snapshot.bees), HiveScene.maxWanderers)
        while wanderers.count > wanted { wanderers.removeLast().removeFromParent() }
        while wanderers.count < wanted {
            let bee = makeBee(width: metrics.radius * 0.3)
            bee.position = randomSpot(metrics)
            bee.zRotation = CGFloat.random(in: 0...(2 * .pi))
            beeLayer.addChild(bee)
            wanderers.append(bee)
            settle(bee)
        }
    }

    /// Sets a bee walking a loop of random spots, or stops it when the hive is still.
    private func settle(_ bee: SKSpriteNode) {
        bee.removeAllActions()
        guard let snapshot, let metrics, !snapshot.isAsleep, !snapshot.reduceMotion else { return }
        let stops = (0..<6).map { _ in randomSpot(metrics) }
        var here = stops[stops.count - 1]
        var steps: [SKAction] = []
        for stop in stops {
            steps.append(leg(from: here, to: stop, speed: metrics.radius * CGFloat.random(in: 0.35...0.7)))
            steps.append(SKAction.wait(forDuration: Double.random(in: 0.5...3)))
            here = stop
        }
        // Walk to where the loop starts, then repeat it.
        let first = leg(from: bee.position, to: here, speed: metrics.radius * 0.5)
        bee.run(SKAction.sequence([first, SKAction.repeatForever(SKAction.sequence(steps))]))
    }

    private func randomSpot(_ metrics: HiveMetrics) -> CGPoint {
        let kind = StructureKind.allCases.randomElement() ?? .queensChamber
        let p = metrics.scenePoint(HiveLayout.slot(kind))
        let angle = CGFloat.random(in: 0...(2 * .pi))
        let distance = metrics.radius * CGFloat.random(in: 0.45...0.8)
        return CGPoint(x: p.x + cos(angle) * distance, y: p.y + sin(angle) * distance)
    }

    /// Turn towards a point, then move there.
    private func leg(from a: CGPoint, to b: CGPoint, speed: CGFloat) -> SKAction {
        let distance = hypot(b.x - a.x, b.y - a.y)
        let turn = SKAction.rotate(toAngle: atan2(b.y - a.y, b.x - a.x), duration: 0.2, shortestUnitArc: true)
        let move = SKAction.move(to: b, duration: Double(distance / max(speed, 1)))
        return SKAction.sequence([turn, move])
    }

    /// Sends short-lived bees along a path, one after another.
    private func fly(count: Int, along points: [CGPoint]) {
        guard let metrics, let start = points.first else { return }
        for i in 0..<count {
            let shift = CGFloat.random(in: -0.18...0.18) * metrics.radius
            let bee = makeBee(width: metrics.radius * 0.36)
            bee.position = CGPoint(x: start.x + shift, y: start.y)
            bee.alpha = 0
            var steps: [SKAction] = [
                SKAction.wait(forDuration: Double(i) * 0.3),
                SKAction.fadeIn(withDuration: 0.2),
            ]
            var here = bee.position
            for point in points.dropFirst() {
                let next = CGPoint(x: point.x + shift, y: point.y)
                steps.append(leg(from: here, to: next, speed: metrics.radius * 1.6))
                here = next
            }
            steps.append(SKAction.fadeOut(withDuration: 0.3))
            steps.append(SKAction.removeFromParent())
            flightLayer.addChild(bee)
            bee.run(SKAction.sequence(steps))
        }
    }

    /// A few loaded foragers sitting at the entrance while the nectar cells are full.
    private func showWaitingForagers() {
        waitingLayer.removeAllChildren()
        guard let snapshot, let metrics, snapshot.foragersWaiting else { return }
        let door = metrics.scenePoint(HiveLayout.entrance)
        for i in -1...1 {
            let bee = makeBee(width: metrics.radius * 0.36)
            bee.position = CGPoint(x: door.x + CGFloat(i) * metrics.radius * 0.4, y: door.y - metrics.radius * 0.5)
            bee.zRotation = .pi / 2
            waitingLayer.addChild(bee)
        }
    }

    private func makeBee(width: CGFloat) -> SKSpriteNode { HiveCellNode.makeBee(width: width) }
}

/// One chamber: an empty dashed cell, or the structure with its level, plus a
/// progress ring and builders while work is going on.
final class HiveCellNode: SKNode {
    private let kind: StructureKind
    private let radius: CGFloat
    private var shown: HiveSnapshot.Cell?
    private var ring: SKShapeNode?

    init(kind: StructureKind, radius: CGFloat) {
        self.kind = kind
        self.radius = radius
        super.init()
    }

    required init?(coder aDecoder: NSCoder) { fatalError("HiveCellNode is only made in code") }

    static func makeBee(width: CGFloat) -> SKSpriteNode {
        let texture = HiveTextures.bee
        let bee = SKSpriteNode(texture: texture)
        let size = texture.size()
        bee.size = CGSize(width: width, height: width * size.height / max(size.width, 1))
        return bee
    }

    func show(_ cell: HiveSnapshot.Cell, isDark: Bool) {
        let old = shown
        shown = cell
        // While a build runs, usually only the ring moves.
        if let old, old.level == cell.level, (old.progress == nil) == (cell.progress == nil) {
            updateRing(cell.progress)
            return
        }
        removeAllChildren()
        ring = nil
        if cell.level > 0 { drawStructure(level: cell.level) } else { drawEmpty(isDark: isDark, plus: cell.progress == nil) }
        if cell.progress != nil {
            drawWork()
            updateRing(cell.progress)
        }
    }

    /// The middle of the picture. The name goes below it, drawn by SwiftUI.
    private var iconCenter: CGPoint { CGPoint(x: 0, y: radius * 0.2) }

    private func drawEmpty(isDark: Bool, plus: Bool) {
        let color = isDark ? UIColor(Art.comb).withAlphaComponent(0.7) : UIColor(Art.ink).withAlphaComponent(0.55)
        let outline = HiveLayout.hexPath(radius: radius * 0.95)
        let fill = SKShapeNode(path: outline)
        fill.fillColor = color.withAlphaComponent(0.06)
        fill.strokeColor = .clear
        addChild(fill)
        let dashes = SKShapeNode(path: outline.copy(dashingWithPhase: 0, lengths: [7, 6]))
        dashes.strokeColor = color
        dashes.lineWidth = 2
        addChild(dashes)
        guard plus else { return }
        let label = SKLabelNode(text: "+")
        label.fontName = "AvenirNext-DemiBold"
        label.fontSize = radius * 0.7
        label.fontColor = color
        label.verticalAlignmentMode = .center
        label.position = iconCenter
        addChild(label)
    }

    private func drawStructure(level: Int) {
        if let texture = HiveTextures.structure(kind) {
            let art = SKSpriteNode(texture: texture)
            let size = texture.size()
            let scale = min(radius * 2 / max(size.width, 1), radius * 1.732 / max(size.height, 1))
            art.size = CGSize(width: size.width * scale, height: size.height * scale)
            addChild(art)
        } else {
            let hex = SKShapeNode(path: HiveLayout.hexPath(radius: radius))
            hex.fillColor = UIColor(Art.color(kind))
            hex.strokeColor = UIColor(Art.ink).withAlphaComponent(0.35)
            hex.lineWidth = 2.5
            addChild(hex)
            let side = radius * 0.5
            let icon = SKSpriteNode(texture: HiveTextures.symbol(kind, side: side))
            icon.size = CGSize(width: side, height: side)
            icon.position = iconCenter
            icon.zPosition = 1
            addChild(icon)
        }

        let badge = SKShapeNode(circleOfRadius: radius * 0.17)
        badge.position = CGPoint(x: radius * 0.45, y: radius * 0.62)
        badge.fillColor = UIColor(Art.ink)
        badge.strokeColor = UIColor(Art.comb)
        badge.lineWidth = 1.5
        badge.zPosition = 4
        let number = SKLabelNode(text: "\(level)")
        number.fontName = "AvenirNext-Bold"
        number.fontSize = radius * 0.21
        number.fontColor = UIColor(Art.comb)
        number.verticalAlignmentMode = .center
        number.horizontalAlignmentMode = .center
        number.zPosition = 1
        badge.addChild(number)
        addChild(badge)
    }

    private func drawWork() {
        let track = SKShapeNode(circleOfRadius: radius * 0.4)
        track.position = iconCenter
        track.fillColor = .clear
        track.strokeColor = UIColor(Art.comb).withAlphaComponent(0.6)
        track.lineWidth = 5
        track.zPosition = 2
        addChild(track)

        let arc = SKShapeNode()
        arc.position = iconCenter
        arc.fillColor = .clear
        arc.strokeColor = UIColor(Art.color(VigorLevel.steady))
        arc.lineWidth = 5
        arc.lineCap = .round
        arc.zPosition = 3
        addChild(arc)
        ring = arc

        // Two builders tapping away at either side.
        for side in [CGFloat(-1), CGFloat(1)] {
            let bee = HiveCellNode.makeBee(width: radius * 0.34)
            bee.position = CGPoint(x: iconCenter.x + side * radius * 0.42, y: iconCenter.y - radius * 0.12)
            bee.zRotation = side < 0 ? 0 : .pi
            bee.zPosition = 5
            let tap = SKAction.sequence([
                SKAction.moveBy(x: -side * radius * 0.08, y: 0, duration: 0.25),
                SKAction.moveBy(x: side * radius * 0.08, y: 0, duration: 0.25),
                SKAction.wait(forDuration: 0.3, withRange: 0.4),
            ])
            bee.run(SKAction.repeatForever(tap))
            addChild(bee)
        }
    }

    private func updateRing(_ progress: Double?) {
        guard let ring, let progress else { return }
        let turn = CGFloat(min(max(progress, 0.01), 1)) * 2 * .pi
        // Starts at the top and runs clockwise (y points up here).
        ring.path = UIBezierPath(arcCenter: .zero, radius: radius * 0.4, startAngle: .pi / 2,
                                 endAngle: .pi / 2 - turn, clockwise: false).cgPath
    }
}
