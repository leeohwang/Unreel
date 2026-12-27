import SpriteKit
import UIKit

/// The hive's world: a honeycomb in a meadow that the player can pan and zoom around
/// in, with the structures where the player put them and the bees at work. It only
/// draws and reports taps and drags; the game itself lives in `GameStore`, which the
/// scene never reads. SwiftUI talks to it through `HiveGuide`.
///
/// This file has the picture. The camera and gestures are in HiveCamera.swift, the bees
/// in HiveBees.swift, placing things in HivePlacing.swift and the wasps in HiveRaid.swift.
final class HiveScene: SKScene {
    // Layers of the world, from the ground up.
    let ground = SKNode()
    let shadows = SKNode()
    /// Structures, plants and bees, sorted by how near they are (`HiveLayout.depth`).
    let stage = SKNode()
    let night = SKSpriteNode(color: UIColor(red: 0.04, green: 0.07, blue: 0.24, alpha: 1), size: HiveLayout.worldSize)
    /// The cold and the snow (Winter/HiveWinter.swift).
    let winter = WinterWeather()
    let glows = SKNode()
    /// The structure in the player's hand, over everything but the labels.
    let hand = SKNode()
    let tags = SKNode()

    /// Everything on the comb, by the structure's or obstacle's id.
    var figures: [UUID: StructureFigure] = [:]
    var twigs: [UUID: TwigFigure] = [:]
    /// What stands where, as of the latest snapshot.
    var map = HiveMap()
    private var clouds: [SKSpriteNode] = []
    private(set) var isBuilt = false

    var snapshot: HiveSnapshot?
    private(set) var selected: UUID?
    /// The camera was at home when a chamber's sheet opened, so it goes back there when the sheet closes.
    private var wasHomeBeforeSheet = false
    private let selection = FootprintMark()

    // Called on the main thread.
    var onTap: ((HiveTarget) -> Void)?
    /// The player holds a finger on a structure, or taps one while rearranging.
    var onPickUp: ((UUID) -> Void)?
    /// The player tapped a chamber that has something to collect (HiveCollect.swift).
    var onCollect: ((Harvest, UUID) -> Void)?
    /// The bubbles over chambers with something to collect, by the chamber's id.
    var bubbles: [UUID: CollectBubble] = [:]
    /// The thing being placed moved to another cell, or can or can't stand there any more.
    var onPlacement: ((HivePlacement) -> Void)?
    /// The camera or the thing being placed moved, so overlays must follow. At most once a frame.
    var onViewChange: (() -> Void)?
    var viewChanged = false
    /// The first picture of the hive is on the screen.
    var onFirstFrame: (() -> Void)?

    // Placing (HivePlacing.swift).
    var placement: HivePlacement?
    var ghost: StructureNode?
    let ghostMark = FootprintMark()
    var gridSprite: SKSpriteNode?
    /// From the finger to the middle of the ghost, while it is dragged.
    var ghostGrip: CGVector?
    var fingerSpot = CGPoint.zero
    var isRearranging = false {
        didSet { showGrid(isRearranging || placement != nil) }
    }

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
    var pendingCelebrations: [UUID] = []

    // Wasps (HiveRaid.swift).
    var wasps: [WaspNode] = []
    var raidEndings: [() -> Void] = []
    var waitingRaid: Int?
    let raidClock = SKNode()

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
    /// Off while a tutorial wants the player to look at one thing.
    var allowsCamera = true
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
        for (layer, z) in [(ground, -1000), (shadows, -500), (stage, 0), (night, 500), (glows, 600), (hand, 700), (tags, 800)] as [(SKNode, CGFloat)] {
            layer.zPosition = z
            addChild(layer)
        }
        night.alpha = 0
        addChild(raidClock)
        addChild(eye)
        addChild(winter)
        eye.addChild(winter.snow)
        camera = eye
    }

    override func didMove(to view: SKView) {
        super.didMove(to: view)
        if !isBuilt {
            isBuilt = true
            buildWorld()
            if let snapshot { show(snapshot, before: nil) }
            if let waitingRaid {
                self.waitingRaid = nil
                startRaid(waitingRaid)
            }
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
        winter.fit(size)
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
        updateBees(dt)
        if let onFirstFrame {
            self.onFirstFrame = nil
            // Once this frame has been drawn.
            DispatchQueue.main.async(execute: onFirstFrame)
        }
        if viewChanged {
            viewChanged = false
            onViewChange?()
        }
    }

    /// A finger on the screen stops the camera where it is.
    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
        super.touchesBegan(touches, with: event)
        if allowsCamera { stopCamera() }
    }

    // MARK: Input from SwiftUI

    func apply(_ new: HiveSnapshot) {
        let old = snapshot
        guard new != old else { return }
        snapshot = new
        if isBuilt { show(new, before: old) }
    }

    /// Lights up the cells of the structure whose sheet is open, shows its name, and
    /// brings it into view above the sheet.
    func highlight(_ id: UUID?) {
        guard id != selected else { return }
        if selected == nil { wasHomeBeforeSheet = isAtHome }
        selected = id
        updateTags(animated: true)
        showSelection()
        if id == nil, isBuilt, wasHomeBeforeSheet, placement == nil {
            // Back to the view of the whole village, with the queen and the bubbles in sight.
            wasHomeBeforeSheet = false
            goHome()
        }
        guard isBuilt, let id, let figure = figures[id] else { return }
        if snapshot?.reduceMotion != true { figure.node.bounce(big: false) }
        reveal(figure.middle)
    }

    /// The sheet is closing to place or move something: the camera stays where it is.
    func staysWhenSheetCloses() { wasHomeBeforeSheet = false }

    private func showSelection() {
        guard let selected, let figure = figures[selected], placement == nil else {
            selection.isHidden = true
            return
        }
        selection.show(figure.kind, at: figure.at, color: UIColor(red: 1, green: 0.86, blue: 0.35, alpha: 1))
    }

    private func show(_ new: HiveSnapshot, before old: HiveSnapshot?) {
        let hasMoved = old.map { !new.hasSamePlaces(as: $0) } ?? true
        if hasMoved {
            map = HiveMap(blocks: new.items.map { HiveMap.Block(id: $0.id, kind: $0.kind, at: $0.at) },
                          obstacles: new.twigs.flatMap(\.cells))
        }
        let moved = showItems(new, before: old, hasMoved: hasMoved)
        showTwigs(new, before: old)
        if hasMoved {
            layoutChanged(moved)
            showSelection()
            refreshPlacement()
        }
        if let old {
            let started = Set(new.trips).subtracting(old.trips).count
            pendingDepartures = min(pendingDepartures + started, 3)
        }
        if old?.isAsleep != new.isAsleep { showNight(new.isAsleep, animated: old != nil) }
        if old?.foragersWaiting != new.foragersWaiting { showWaitingForagers(new.foragersWaiting) }
        if old?.reduceMotion != new.reduceMotion { moveClouds(!new.reduceMotion) }
        if old?.isWintering != new.isWintering || old?.reduceMotion != new.reduceMotion {
            showWinter(new.isWintering, animated: old != nil)
        }
        // To the queen when winter comes, and back to the whole hive when it ends.
        if let old, old.isWintering != new.isWintering {
            goHome()
            updateTags(animated: true)
        }
        if old?.pace != new.pace || old?.reduceMotion != new.reduceMotion {
            // Everyone starts over at the new speed.
            restartBees()
        }
        if let old, Set(old.trades.keys) != Set(new.trades.keys) { tradesChanged() }
        showQueen()
        showBubbles(new, animated: old != nil)
        needsRoster = true
        // Now it is known where the chambers are.
        if old == nil { cameraLimitsChanged() }
    }

    /// Brings the structures up to date and returns the ones that are new or have moved.
    private func showItems(_ new: HiveSnapshot, before old: HiveSnapshot?, hasMoved: Bool) -> Set<UUID> {
        var before: [UUID: HiveSnapshot.Item] = [:]
        for item in old?.items ?? [] { before[item.id] = item }
        var walls = Set<Hex>()
        if hasMoved { for item in new.items where item.kind == .wall { walls.insert(item.at) } }
        var moved = Set<UUID>()

        for item in new.items {
            let known = before.removeValue(forKey: item.id)
            let figure: StructureFigure
            if let ready = figures[item.id] {
                figure = ready
                if figure.at != item.at || known?.at != item.at {
                    if figure.at != item.at { figure.stand(at: item.at) }
                    moved.insert(item.id)
                }
            } else {
                figure = makeFigure(item, isAsleep: new.isAsleep)
                figures[item.id] = figure
                moved.insert(item.id)
                if old != nil, !new.reduceMotion { figure.node.bounce(big: false) }
            }
            if item.kind == .wall {
                if hasMoved { figure.node.show(level: 1, isWorkedOn: false, variant: joins(of: item.at, among: walls)) }
            } else if known != item || figure.node.level < 0 {
                show(item, on: figure)
            }
            if let known, item.level > known.level { pendingCelebrations.append(item.id) }
        }
        for id in before.keys { figures.removeValue(forKey: id)?.remove() }
        return moved
    }

    /// Which of the six neighbors of a wall piece are walls too, one bit each.
    private func joins(of hex: Hex, among walls: Set<Hex>) -> Int {
        var bits = 0
        for (i, step) in Hex.neighbors.enumerated() where walls.contains(hex + step) { bits |= 1 << i }
        return bits
    }

    private func makeFigure(_ item: HiveSnapshot.Item, isAsleep: Bool) -> StructureFigure {
        let node = StructureNode(kind: item.kind, variant: item.variant)
        stage.addChild(node)
        let width = HiveLayout.halfWidth(item.kind) * 2.6
        // A wide, firm shadow sets each chamber apart from the floor.
        let shade = SKSpriteNode(texture: HiveTextures.shadow, size: CGSize(width: width * 1.12, height: width * 0.72))
        shadows.addChild(shade)
        var plot: FootprintMark?
        if !item.kind.isInstant {
            let cells = FootprintMark()
            cells.cellScale = 1.04
            cells.alpha = 0.5
            cells.zPosition = -1
            shadows.addChild(cells)
            plot = cells
        }
        var tag: StructureTag?
        var light: SKSpriteNode?
        if !item.kind.isInstant {
            let plate = StructureTag(name: item.kind.name)
            plate.setScale(tagScale)
            plate.setShowsName(showsNames || item.id == selected, animated: false)
            tags.addChild(plate)
            tag = plate

            let lamp = SKSpriteNode(texture: HiveTextures.glow, size: CGSize(width: width * 1.15, height: width * 0.9))
            lamp.color = UIColor(red: 1, green: 0.72, blue: 0.30, alpha: 1)
            lamp.colorBlendFactor = 1
            lamp.blendMode = .add
            glows.addChild(lamp)
            light = lamp
            rest(lamp, of: item.kind, isAsleep: isAsleep, duration: 0)
        }
        let figure = StructureFigure(kind: item.kind, node: node, shade: shade, plot: plot, tag: tag, light: light, at: item.at)
        figure.stand(at: item.at)
        return figure
    }

    private func show(_ item: HiveSnapshot.Item, on figure: StructureFigure) {
        figure.node.show(level: item.level, isWorkedOn: item.progress != nil, variant: item.variant)
        figure.tag?.show(level: item.level)
        if let progress = item.progress {
            let bar = figure.bar ?? makeBar()
            bar.isHidden = figure.isLifted
            figure.bar = bar
            bar.show(progress: progress, timeLeft: item.timeLeft)
        } else {
            figure.bar?.removeFromParent()
            figure.bar = nil
        }
        figure.placeBar()
    }

    private func makeBar() -> BuildBar {
        let bar = BuildBar(scale: tagScale)
        tags.addChild(bar)
        return bar
    }

    private func showTwigs(_ new: HiveSnapshot, before old: HiveSnapshot?) {
        guard old?.twigs != new.twigs else { return }
        var gone = Set(twigs.keys)
        for twig in new.twigs {
            gone.remove(twig.id)
            let figure: TwigFigure
            if let ready = twigs[twig.id] {
                figure = ready
            } else {
                figure = TwigFigure(twig)
                stage.addChild(figure.node)
                if let shade = figure.shade { shadows.addChild(shade) }
                twigs[twig.id] = figure
            }
            if let progress = twig.progress {
                let bar = figure.bar ?? makeBar()
                figure.bar = bar
                figure.placeBar()
                bar.show(progress: progress, timeLeft: twig.timeLeft)
            } else {
                figure.bar?.removeFromParent()
                figure.bar = nil
            }
        }
        for id in gone {
            guard let figure = twigs.removeValue(forKey: id) else { continue }
            if figure.isRuin {
                // The builders' work starts in its place, with the same picture.
                figure.vanish()
                continue
            }
            if figure.isBig, !new.reduceMotion {
                // It breaks up.
                let middle = CGPoint(x: figure.middle.x, y: figure.middle.y + figure.topHeight * 0.4)
                chips(at: middle, depth: figure.node.zPosition + 0.05, away: 0, count: 14, reach: figure.halfWidth * 1.6)
                sparkle(at: middle, reach: figure.halfWidth, count: 10)
            }
            figure.remove()
        }
        rocksChanged()
    }

    // MARK: Building the world

    private func buildWorld() {
        drawGround()
        plantMeadow()

        let gate = StructureNode.sprite(HiveTextures.gate, on: HiveTextures.largeCanvas)
        gate.position = gatePoint
        gate.zPosition = HiveLayout.depth(gate.position.y)
        stage.addChild(gate)
        let shade = SKSpriteNode(texture: HiveTextures.shadow, size: CGSize(width: 220, height: 123))
        shade.position = CGPoint(x: gatePoint.x + 14, y: gatePoint.y - 8)
        shadows.addChild(shade)

        // Wider than the base standing on it, which would hide it otherwise.
        selection.cellScale = 1.3
        selection.zPosition = -400
        addChild(selection)
        // Under what is in the player's hand, which is held a little above it.
        ghostMark.cellScale = 1.12
        ghostMark.zPosition = -1
        hand.addChild(ghostMark)
    }

    /// The middle of the gate, where foragers leave and return.
    var gatePoint: CGPoint { HiveLayout.point(Balance.gate) }

    private func drawGround() {
        if let image = HiveTextures.backgroundImage {
            ground.addChild(SKSpriteNode(texture: image, size: HiveLayout.worldSize))
            return
        }
        ground.addChild(SKSpriteNode(texture: HiveTextures.meadow, size: HiveLayout.worldSize))
        if let image = HiveTextures.combImage {
            let comb = SKSpriteNode(texture: image, size: HiveGround.area.size)
            comb.zPosition = 1
            ground.addChild(comb)
            return
        }
        // The cells are drawn while the hive already shows.
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            for index in 0..<(HiveGround.columns * HiveGround.rows) {
                let image = HiveGround.picture(index)
                DispatchQueue.main.async { [weak self] in self?.layComb(image, index) }
            }
        }
    }

    private func layComb(_ image: UIImage, _ index: Int) {
        let texture = SKTexture(image: image)
        texture.usesMipmaps = true
        let side = HiveGround.side + HiveGround.overlap * 2
        let sprite = SKSpriteNode(texture: texture, size: CGSize(width: side, height: side))
        sprite.position = HiveGround.middle(of: index)
        sprite.zPosition = 1
        ground.addChild(sprite)
        guard snapshot?.reduceMotion != true else { return }
        sprite.alpha = 0
        sprite.run(SKAction.fadeIn(withDuration: 0.25))
    }

    private func plantMeadow() {
        guard HiveTextures.backgroundImage == nil else { return }
        var random = HiveRandom(5)
        let area = HiveLayout.worldRect.insetBy(dx: 20, dy: 40)
        var taken: [CGPoint] = []
        for _ in 0..<700 where taken.count < 150 {
            let p = CGPoint(x: random.between(area.minX, area.maxX), y: random.between(area.minY, area.maxY))
            let ring = HiveLayout.ring(of: p)
            let blocksTrail = abs(p.x) < 150 && p.y < 0 && p.y > -900
            // Low plants next to the comb, tall flowers further out.
            let isNear = ring < 15
            let room: CGFloat = isNear ? 74 : 145
            guard ring > 13.3, !blocksTrail, !taken.contains(where: { hypot($0.x - p.x, $0.y - p.y) < room }) else { continue }
            taken.append(p)
            let variant = isNear ? 3 + Int(random.between(0, 4.99)) % 5 : Int(random.between(0, CGFloat(HiveTextures.plantCount) - 0.01))
            let plant = SKSpriteNode(texture: HiveTextures.plant(variant), size: CGSize(width: 100, height: 150))
            plant.anchorPoint = CGPoint(x: 0.5, y: 6.0 / 150.0)
            plant.setScale(isNear ? random.between(0.8, 1.15) : random.between(1.3, 2.1))
            plant.position = p
            plant.zPosition = HiveLayout.depth(p.y)
            plant.name = isNear ? "plant" : "far plant"
            stage.addChild(plant)
        }
    }

    // MARK: Weather and night

    /// Soft cloud shadows drift over the meadow and the flowers at the comb's edge sway.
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

    private static let lampAlpha: CGFloat = 0.34

    private func showNight(_ asleep: Bool, animated: Bool) {
        let duration = animated ? 1.2 : 0
        fade(night, to: asleep ? 0.62 : 0, duration)
        for figure in figures.values {
            if let light = figure.light { rest(light, of: figure.kind, isAsleep: asleep, duration: duration) }
        }
    }

    /// A chamber's light: on at night, off by day. The Queen's Chamber keeps a soft warm glow
    /// by day that slowly breathes, so the eye finds the heart of the hive first.
    private func rest(_ light: SKSpriteNode, of kind: StructureKind, isAsleep: Bool, duration: TimeInterval) {
        light.removeAllActions()
        guard kind == .queensChamber, !isAsleep else {
            fade(light, to: isAsleep ? HiveScene.lampAlpha : 0, duration)
            return
        }
        guard snapshot?.reduceMotion != true else {
            fade(light, to: 0.2, duration)
            return
        }
        let up = SKAction.fadeAlpha(to: 0.3, duration: 1.6)
        let down = SKAction.fadeAlpha(to: 0.14, duration: 1.6)
        up.timingMode = .easeInEaseOut
        down.timingMode = .easeInEaseOut
        light.run(SKAction.sequence([SKAction.fadeAlpha(to: 0.14, duration: duration),
                                     SKAction.repeatForever(SKAction.sequence([up, down]))]))
    }

    private func fade(_ node: SKNode, to alpha: CGFloat, _ duration: TimeInterval) {
        node.removeAllActions()
        if duration == 0 { node.alpha = alpha } else { node.run(SKAction.fadeAlpha(to: alpha, duration: duration)) }
    }

    // MARK: Labels

    /// Labels grow with the visible area, so they stay about the same size on screen.
    var tagScale: CGFloat { min(max(eye.xScale, 0.8), 2.6) }
    /// From closer than the usual distance every chamber shows its name. Not in winter, when they would run under the Wake button.
    private var showsNames: Bool { eye.xScale < homeScale * 0.9 && snapshot?.isWintering != true }

    /// Called whenever the zoom or the selection changes.
    func updateTags(animated: Bool) {
        let scale = tagScale
        let names = showsNames
        for (id, figure) in figures {
            figure.tag?.setScale(scale)
            figure.tag?.setShowsName(names || id == selected, animated: animated)
            figure.bar?.setScale(scale)
        }
        for twig in twigs.values { twig.bar?.setScale(scale) }
        for bubble in bubbles.values { bubble.setScale(scale) }
    }

    // MARK: Taps

    /// The structure drawn at a point of the world, the nearest one first.
    func structure(at p: CGPoint) -> UUID? {
        let onGround = map.structure(on: HiveLayout.hex(at: p))
        var best: (id: UUID, y: CGFloat)?
        for (id, figure) in figures {
            let middle = figure.middle
            let dx = abs(p.x - middle.x), dy = p.y - middle.y
            let onWalls = dx < HiveLayout.halfWidth(figure.kind) * 0.8 && dy >= 0 && dy < figure.node.topHeight + 10
            let onLabel = figure.tag != nil && dx < 14 * tagScale && dy < 0 && dy > -HiveLayout.front(figure.kind) - 13 * tagScale
            guard id == onGround || onWalls || onLabel else { continue }
            if best == nil || middle.y < (best?.y ?? 0) { best = (id, middle.y) }
        }
        return best?.id
    }

    private func twig(at p: CGPoint) -> UUID? {
        let hex = HiveLayout.hex(at: p)
        return twigs.first { $0.value.cells.contains(hex) }?.key ?? rock(at: p)
    }

    /// The rock or ruin whose picture is at a point, also above its own cells.
    private func rock(at p: CGPoint) -> UUID? {
        twigs.filter { _, rock in
            rock.isBig && abs(p.x - rock.middle.x) < rock.halfWidth * 0.7
                && p.y >= rock.middle.y && p.y < rock.middle.y + rock.topHeight
        }.min { $0.value.middle.y < $1.value.middle.y }?.key
    }

    /// The rock or ruin stands in front of the structure at the same point, so the tap is meant for it.
    private func rock(at p: CGPoint, before structure: UUID?) -> UUID? {
        guard let id = rock(at: p), let rock = twigs[id] else { return nil }
        if let structure, let figure = figures[structure], figure.middle.y < rock.middle.y { return nil }
        return id
    }

    func tapped(at p: CGPoint) {
        if let placement {
            // A tap beside the thing being placed moves it there, for those who can't drag.
            let hex = HiveLayout.hex(at: p)
            if !Balance.footprint(placement.kind).contains(where: { $0 + placement.at == hex }) { moveGhost(toward: p) }
        } else if !isRearranging, let (what, id) = bubble(at: p) {
            onCollect?(what, id)
        } else if !isRearranging, let id = rock(at: p, before: structure(at: p)) {
            onTap?(.obstacle(id))
        } else if let id = structure(at: p) {
            if isRearranging { onPickUp?(id) } else if let bubble = bubbles[id], !bubble.isBlocked { onCollect?(bubble.what, id) } else { onTap?(.structure(id)) }
        } else if !isRearranging, let id = twig(at: p) {
            onTap?(.obstacle(id))
        }
    }

    // MARK: For overlays

    /// The top of a structure's picture, in world points.
    func top(of id: UUID) -> CGPoint? {
        guard let figure = figures[id] else { return nil }
        return CGPoint(x: figure.middle.x, y: figure.middle.y + figure.node.topHeight)
    }
}
