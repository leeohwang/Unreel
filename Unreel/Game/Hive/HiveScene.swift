import SpriteKit
import UIKit

/// Everything the scene needs to draw, copied out of the game state by SwiftUI.
struct HiveSnapshot: Equatable {
    struct Cell: Equatable {
        var level: Int
        /// 0...1 while being built or upgraded, otherwise nil.
        var progress: Double?
        /// The countdown over the building, such as "3:20:05".
        var timeLeft = ""
    }

    var cells: [StructureKind: Cell]
    var bees: Int
    var trips: [UUID]
    var hasNectar: Bool
    var foragersWaiting: Bool
    var isAsleep: Bool
    /// How fast the bees go about their work; 1 is normal.
    var pace: Double
    var reduceMotion: Bool

    func level(_ kind: StructureKind) -> Int { cells[kind]?.level ?? 0 }
}

/// The hive's world: a meadow clearing the player can pan and zoom around in, with
/// the six structures and the bees at work. It only draws and reports taps; the
/// game itself lives in `GameStore`, which the scene never reads.
///
/// This file has the picture. The camera is in HiveCamera.swift, the bees in HiveBees.swift.
final class HiveScene: SKScene {
    // Layers of the world, from the ground up.
    let ground = SKNode()
    let shadows = SKNode()
    /// Structures, plants and bees, sorted by how near they are (`HiveLayout.depth`).
    let stage = SKNode()
    let night = SKSpriteNode(color: UIColor(red: 0.04, green: 0.07, blue: 0.24, alpha: 1), size: HiveLayout.worldSize)
    let glows = SKNode()
    let tags = SKNode()

    var structures: [StructureKind: StructureNode] = [:]
    private var labels: [StructureKind: StructureTag] = [:]
    private var bars: [StructureKind: BuildBar] = [:]
    private var lights: [StructureKind: SKSpriteNode] = [:]
    private var shades: [StructureKind: SKSpriteNode] = [:]
    private var clouds: [SKSpriteNode] = []
    private var isBuilt = false

    var snapshot: HiveSnapshot?
    private(set) var selected: StructureKind?

    /// Called on the main actor when a structure is tapped.
    var onTap: (@MainActor (StructureKind) -> Void)?

    // Bees (HiveBees.swift).
    var bees: [BeeNode] = []
    var queen: BeeNode?
    var waitingForagers: SKNode?
    var needsRoster = false
    var hasPlacedBees = false
    /// Things to show once the hive is in front of the user.
    var pendingDepartures = 0
    var pendingArrivals: [Double] = []
    var pendingHatchlings = 0
    var pendingCelebrations: [StructureKind] = []

    // Camera (HiveCamera.swift).
    let eye = SKCameraNode()
    var recognizers: [UIGestureRecognizer] = []
    var insets = UIEdgeInsets.zero
    var isAtHome = true
    var glideVelocity = CGVector.zero
    var cameraGoal: CameraGoal?
    var pinchAnchor: CGPoint?
    var pinchStartScale: CGFloat = 1
    var isDragging = false
    private var lastTime: TimeInterval = 0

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
        backgroundColor = HiveTextures.meadowInk.ui
        for (layer, z) in [(ground, -1000), (shadows, -500), (stage, 0), (night, 500), (glows, 600), (tags, 800)] as [(SKNode, CGFloat)] {
            layer.zPosition = z
            addChild(layer)
        }
        night.alpha = 0
        addChild(eye)
        camera = eye
    }

    override func didMove(to view: SKView) {
        super.didMove(to: view)
        if !isBuilt {
            isBuilt = true
            buildWorld()
            if let snapshot { show(snapshot, before: nil) }
        }
        addGestures(to: view)
        cameraLimitsChanged()
    }

    override func willMove(from view: SKView) {
        super.willMove(from: view)
        removeGestures(from: view)
    }

    override func didChangeSize(_ oldSize: CGSize) {
        super.didChangeSize(oldSize)
        guard isBuilt else { return }
        cameraLimitsChanged()
    }

    /// Pausing happens here, and not when `isShowing` changes, because SpriteKit
    /// unpauses the scene by itself whenever the app comes back to the foreground.
    override func update(_ currentTime: TimeInterval) {
        guard isShowing else {
            isPaused = true
            return
        }
        let dt = min(max(currentTime - lastTime, 0), 0.1)
        lastTime = currentTime
        moveCamera(dt)
        updateBees()
    }

    /// A finger on the screen stops the camera where it is.
    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
        super.touchesBegan(touches, with: event)
        stopCamera()
    }

    // MARK: Input from SwiftUI

    func apply(_ new: HiveSnapshot) {
        let old = snapshot
        guard new != old else { return }
        snapshot = new
        if isBuilt { show(new, before: old) }
    }

    /// Shows the name of the structure whose sheet is open, and brings it into view above the sheet.
    func highlight(_ kind: StructureKind?) {
        guard kind != selected else { return }
        selected = kind
        updateTags(animated: true)
        guard isBuilt, let kind else { return }
        if snapshot?.reduceMotion != true { structures[kind]?.bounce(big: false) }
        reveal(kind)
    }

    private func show(_ new: HiveSnapshot, before old: HiveSnapshot?) {
        for kind in StructureKind.allCases {
            let cell = new.cells[kind] ?? HiveSnapshot.Cell(level: 0, progress: nil)
            if old == nil || old?.cells[kind] != cell { show(cell, for: kind) }
            if let old, new.level(kind) > old.level(kind) { pendingCelebrations.append(kind) }
        }
        if let old {
            let started = Set(new.trips).subtracting(old.trips).count
            pendingDepartures = min(pendingDepartures + started, 3)
        }
        if old?.isAsleep != new.isAsleep { showNight(new.isAsleep, animated: old != nil) }
        if old?.foragersWaiting != new.foragersWaiting { showWaitingForagers(new.foragersWaiting) }
        if old?.reduceMotion != new.reduceMotion { moveClouds(!new.reduceMotion) }
        if old?.pace != new.pace || old?.reduceMotion != new.reduceMotion {
            // Everyone starts over at the new speed.
            restartBees()
        }
        showQueen()
        needsRoster = true
    }

    private func show(_ cell: HiveSnapshot.Cell, for kind: StructureKind) {
        guard let node = structures[kind] else { return }
        node.show(level: cell.level, isWorkedOn: cell.progress != nil)
        labels[kind]?.show(level: cell.level)
        shades[kind]?.isHidden = cell.level == 0
        lights[kind]?.isHidden = cell.level == 0 && cell.progress == nil
        guard let progress = cell.progress else {
            bars.removeValue(forKey: kind)?.removeFromParent()
            return
        }
        let bar: BuildBar
        if let ready = bars[kind] {
            bar = ready
        } else {
            bar = BuildBar(scale: tagScale)
            tags.addChild(bar)
            bars[kind] = bar
        }
        bar.position = CGPoint(x: node.position.x, y: node.position.y + node.topHeight + 26)
        bar.show(progress: progress, timeLeft: cell.timeLeft)
    }

    // MARK: Building the world

    private func buildWorld() {
        drawGround()
        plantMeadow()

        let gate = StructureNode.sprite(HiveTextures.gate)
        gate.position = HiveLayout.entrance
        gate.zPosition = HiveLayout.depth(gate.position.y)
        stage.addChild(gate)
        addShadow(at: gate.position, width: 220)

        for kind in StructureKind.allCases {
            let point = HiveLayout.point(kind)
            let node = StructureNode(kind: kind)
            node.position = point
            node.zPosition = HiveLayout.depth(point.y)
            stage.addChild(node)
            structures[kind] = node
            shades[kind] = addShadow(at: point, width: 290)

            let tag = StructureTag(name: kind.name)
            tag.position = CGPoint(x: point.x, y: point.y - 66)
            tags.addChild(tag)
            labels[kind] = tag

            let light = SKSpriteNode(texture: HiveTextures.glow, size: CGSize(width: 330, height: 260))
            light.position = CGPoint(x: point.x, y: point.y + 20)
            light.color = UIColor(red: 1, green: 0.72, blue: 0.30, alpha: 1)
            light.colorBlendFactor = 1
            light.blendMode = .add
            light.alpha = 0
            glows.addChild(light)
            lights[kind] = light
        }
        // The camera may already have been set, before there were labels to size.
        updateTags(animated: false)
    }

    @discardableResult
    private func addShadow(at point: CGPoint, width: CGFloat) -> SKSpriteNode {
        let shadow = SKSpriteNode(texture: HiveTextures.shadow, size: CGSize(width: width, height: width * 0.56))
        shadow.position = CGPoint(x: point.x + 14, y: point.y - 8)
        shadows.addChild(shadow)
        return shadow
    }

    private func drawGround() {
        if let image = HiveTextures.backgroundImage {
            ground.addChild(SKSpriteNode(texture: image, size: HiveLayout.worldSize))
            return
        }
        ground.addChild(SKSpriteNode(texture: HiveTextures.meadow, size: HiveLayout.worldSize))
        var random = HiveRandom(21)
        for q in -5...5 {
            for r in -14...14 {
                let point = HiveLayout.point(HexSlot(q: q, r: r))
                let far = hypot(point.x / 440, (point.y - 10) / 555) + random.between(-0.06, 0.06)
                // A round clearing, and a trail from the gate out into the meadow.
                guard far < 1 || (abs(q) < 1 && point.y < 0) else { continue }
                let tile = SKSpriteNode(texture: HiveTextures.tile(Int(random.between(0, 3.99))))
                tile.size = CGSize(width: 124, height: 78)
                // The hexagon's middle sits a little above the middle of the picture.
                tile.anchorPoint = CGPoint(x: 0.5, y: 42.0 / 78.0)
                tile.position = point
                tile.zPosition = 1
                ground.addChild(tile)
            }
        }
    }

    private func plantMeadow() {
        guard HiveTextures.backgroundImage == nil else { return }
        var random = HiveRandom(5)
        let area = HiveLayout.worldRect.insetBy(dx: 20, dy: 40)
        var taken: [CGPoint] = []
        for _ in 0..<420 where taken.count < 95 {
            let p = CGPoint(x: random.between(area.minX, area.maxX), y: random.between(area.minY, area.maxY))
            let far = hypot(p.x / 455, (p.y - 5) / 590)
            let blocksTrail = abs(p.x) < 100 && p.y < 0
            guard far > 1, !blocksTrail, !taken.contains(where: { hypot($0.x - p.x, $0.y - p.y) < 72 }) else { continue }
            taken.append(p)
            // Low plants next to the clearing, tall flowers further out.
            let variant = far < 1.12 ? 3 + Int(random.between(0, 4.99)) % 5 : Int(random.between(0, CGFloat(HiveTextures.plantCount) - 0.01))
            let plant = SKSpriteNode(texture: HiveTextures.plant(variant), size: CGSize(width: 100, height: 150))
            plant.anchorPoint = CGPoint(x: 0.5, y: 6.0 / 150.0)
            plant.setScale(random.between(0.85, 1.25))
            plant.position = p
            plant.zPosition = HiveLayout.depth(p.y)
            plant.name = "plant"
            stage.addChild(plant)
        }
    }

    // MARK: Weather and night

    /// Soft cloud shadows drift over the meadow and the flowers sway.
    private func moveClouds(_ moving: Bool) {
        for cloud in clouds { cloud.removeFromParent() }
        clouds = []
        stage.enumerateChildNodes(withName: "plant") { plant, _ in
            plant.removeAllActions()
            plant.zRotation = 0
        }
        guard moving else { return }

        var random = HiveRandom(3)
        stage.enumerateChildNodes(withName: "plant") { plant, _ in
            let time = Double(random.between(1.6, 2.8))
            let left = SKAction.rotate(toAngle: 0.045, duration: time)
            let right = SKAction.rotate(toAngle: -0.045, duration: time)
            left.timingMode = .easeInEaseOut
            right.timingMode = .easeInEaseOut
            plant.run(SKAction.repeatForever(SKAction.sequence([left, right])))
        }

        let edge = HiveLayout.worldSize.width / 2 + 420
        for (i, y) in [CGFloat(420), -260].enumerated() {
            let cloud = SKSpriteNode(texture: HiveTextures.shadow, size: CGSize(width: 780, height: 430))
            cloud.alpha = 0.2
            cloud.zPosition = 450
            cloud.position = CGPoint(x: i == 0 ? -200 : 500, y: y)
            let speed: CGFloat = 16
            cloud.run(SKAction.sequence([
                SKAction.moveTo(x: edge, duration: Double((edge - cloud.position.x) / speed)),
                SKAction.repeatForever(SKAction.sequence([
                    SKAction.moveTo(x: -edge, duration: 0),
                    SKAction.moveTo(x: edge, duration: Double(edge * 2 / speed)),
                ])),
            ]))
            addChild(cloud)
            clouds.append(cloud)
        }
    }

    private func showNight(_ asleep: Bool, animated: Bool) {
        let duration = animated ? 1.2 : 0
        fade(night, to: asleep ? 0.62 : 0, duration)
        for light in lights.values { fade(light, to: asleep ? 0.34 : 0, duration) }
    }

    private func fade(_ node: SKNode, to alpha: CGFloat, _ duration: TimeInterval) {
        node.removeAllActions()
        if duration == 0 { node.alpha = alpha } else { node.run(SKAction.fadeAlpha(to: alpha, duration: duration)) }
    }

    // MARK: Labels

    /// Labels grow with the visible area, so they stay the same size on screen.
    var tagScale: CGFloat { min(max(eye.xScale, 0.8), 2.4) }

    /// Called whenever the zoom or the selection changes.
    func updateTags(animated: Bool) {
        let scale = tagScale
        let isClose = eye.xScale < 1.45
        for (kind, tag) in labels {
            tag.setScale(scale)
            tag.setShowsName(isClose || kind == selected, animated: animated)
        }
        for bar in bars.values { bar.setScale(scale) }
    }

    // MARK: Taps

    /// The structure drawn at a point of the world, the nearest one first.
    func structure(at p: CGPoint) -> StructureKind? {
        let nearestFirst = structures.values.sorted { $0.position.y < $1.position.y }
        for node in nearestFirst {
            let dx = abs(p.x - node.position.x), dy = p.y - node.position.y
            let onBase = dx < 112 && abs(dy) < 66
            let onWalls = dx < 86 && dy >= 0 && dy < node.topHeight + 12
            let onLabel = dx < 60 && dy < 0 && dy > -66 - 14 * tagScale
            if onBase || onWalls || onLabel { return node.kind }
        }
        return nil
    }

    func tapped(at p: CGPoint) {
        guard let kind = structure(at: p), let onTap else { return }
        Task { @MainActor in onTap(kind) }
    }
}
