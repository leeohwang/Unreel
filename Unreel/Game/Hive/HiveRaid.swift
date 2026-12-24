import SpriteKit
import UIKit

/// A wasp. Like a bee it stands on the ground for sorting, with its picture lifted above.
final class WaspNode: SKNode {
    private let lift = SKNode()
    private let picture = SKSpriteNode(texture: HiveTextures.wasp, size: HiveTextures.waspSize)

    init(altitude: CGFloat) {
        super.init()
        let shadow = SKSpriteNode(texture: HiveTextures.shadow, size: CGSize(width: 44, height: 18))
        shadow.zPosition = -0.01
        shadow.alpha = 0.5
        addChild(shadow)
        lift.position.y = altitude
        addChild(lift)
        picture.anchorPoint = CGPoint(x: 0.5, y: 0.3)
        lift.addChild(picture)
        setScale(1.35)
        guard !HiveTextures.hasWaspImage else { return }
        for i in 0..<2 {
            let wing = SKSpriteNode(texture: HiveTextures.wing, size: CGSize(width: 15, height: 29))
            wing.anchorPoint = CGPoint(x: 0.5, y: 0.05)
            wing.position = CGPoint(x: 11 - CGFloat(i) * 5, y: 12)
            wing.zRotation = 0.5 + CGFloat(i) * 0.3
            wing.zPosition = i == 0 ? 0.002 : 0.001
            wing.name = "wing"
            picture.addChild(wing)
        }
    }

    required init?(coder aDecoder: NSCoder) { fatalError("WaspNode is only made in code") }

    func face(_ dx: CGFloat) {
        guard abs(dx) > 1 else { return }
        picture.xScale = dx < 0 ? -1 : 1
    }

    /// Beats its wings and bobs in the air.
    func buzz() {
        for wing in picture.children where wing.name == "wing" {
            wing.run(SKAction.repeatForever(SKAction.sequence([
                SKAction.scaleY(to: 0.35, duration: 0.045), SKAction.scaleY(to: 1, duration: 0.045),
            ])))
        }
        picture.run(SKAction.repeatForever(SKAction.sequence([
            SKAction.moveBy(x: 0, y: 5, duration: 0.2), SKAction.moveBy(x: 0, y: -5, duration: 0.2),
        ])))
    }
}

/// The wasp raid of the intro: a scripted scene of about eleven seconds. Wasps fly in
/// from the top, guard bees meet them behind the Queen's Chamber, there is a scuffle,
/// the wasps flee, and the chips of wax that fell off the chamber are put back. Nothing
/// in the game changes.
extension HiveScene {
    private static let arrival = 2.6
    private static let scuffle = 4.0
    private static let length = 11.0

    /// `completion` is called on the main thread when it is over. If a raid is already
    /// going on, no second one starts and `completion` is called when the first ends.
    func playRaid(wasps count: Int, completion: @escaping () -> Void) {
        raidEndings.append(completion)
        guard raidEndings.count == 1 else { return }
        if isBuilt { startRaid(count) } else { waitingRaid = count }
    }

    /// Just behind the chamber, so the scuffle is over its roof on screen.
    private var raidField: CGPoint {
        let middle = figures.values.first { $0.kind == .queensChamber }?.middle ?? .zero
        return CGPoint(x: middle.x, y: middle.y + 70)
    }

    /// Puts the scuffle in the middle of the screen. Everyone in it flies well above the ground.
    func focusOnRaid() {
        focus(on: CGPoint(x: raidField.x, y: raidField.y + 100), zoom: 1)
    }

    func startRaid(_ count: Int) {
        let count = min(max(count, 1), 12)
        let chamber = figures.values.first { $0.kind == .queensChamber }
        let field = raidField

        if snapshot?.reduceMotion == true {
            showStillRaid(count, at: field)
            return
        }

        // From beyond the top of the screen, but never so far that they'd have to race.
        let top = min(max(eye.position.y + size.height * eye.xScale / 2 + 120, field.y + 600), field.y + 1500)
        for i in 0..<count { sendWasp(i, of: count, from: top, to: field) }
        sendGuards(against: count, to: field)

        let puffs = SKAction.repeat(SKAction.sequence([
            SKAction.run { [weak self] in
                self?.scufflePuff(at: CGPoint(x: field.x + CGFloat.random(in: -140...140), y: field.y + CGFloat.random(in: -45...45)))
            },
            SKAction.wait(forDuration: 0.22),
        ]), count: Int(HiveScene.scuffle / 0.22))
        raidClock.run(SKAction.sequence([SKAction.wait(forDuration: HiveScene.arrival + 0.2), puffs]))
        if let chamber { dropChips(from: chamber) }
        raidClock.run(SKAction.sequence([
            SKAction.wait(forDuration: HiveScene.length),
            SKAction.run { [weak self] in self?.endRaid() },
        ]))
    }

    private func endRaid() {
        for wasp in wasps { wasp.removeFromParent() }
        wasps = []
        let endings = raidEndings
        raidEndings = []
        // After this frame, so the callers may do anything to the scene.
        DispatchQueue.main.async { for ending in endings { ending() } }
    }

    /// With Reduce Motion: the wasps are there for a moment, then they are gone.
    private func showStillRaid(_ count: Int, at field: CGPoint) {
        for i in 0..<count {
            let wasp = makeWasp()
            wasp.position = place(i, of: count, around: field)
            wasp.face(i % 2 == 0 ? 10 : -10)
            wasp.alpha = 0
            wasp.run(SKAction.sequence([
                SKAction.fadeIn(withDuration: 0.4), SKAction.wait(forDuration: 1.1), SKAction.fadeOut(withDuration: 0.4),
            ]))
        }
        raidClock.run(SKAction.sequence([
            SKAction.wait(forDuration: 2),
            SKAction.run { [weak self] in self?.endRaid() },
        ]))
    }

    private func makeWasp() -> WaspNode {
        let wasp = WaspNode(altitude: 78)
        stage.addChild(wasp)
        wasps.append(wasp)
        return wasp
    }

    /// Everyone's own spot in the scuffle.
    private func place(_ i: Int, of count: Int, around field: CGPoint) -> CGPoint {
        let angle = CGFloat(i) / CGFloat(max(count, 1)) * 2 * .pi + 0.4
        return CGPoint(x: field.x + cos(angle) * 140, y: field.y + sin(angle) * 55)
    }

    private func sendWasp(_ i: Int, of count: Int, from top: CGFloat, to field: CGPoint) {
        let wasp = makeWasp()
        wasp.buzz()
        let spot = place(i, of: count, around: field)
        let side: CGFloat = i % 2 == 0 ? -1 : 1
        let start = CGPoint(x: field.x + side * CGFloat.random(in: 60...320), y: top + CGFloat.random(in: 0...80))
        wasp.position = start
        wasp.face(spot.x - start.x)

        let dive = SKAction.move(to: spot, duration: HiveScene.arrival - 0.4)
        dive.timingMode = .easeOut
        var steps = [SKAction.wait(forDuration: Double(i % 4) * 0.12), dive]
        steps += hops(around: field, from: spot, lasting: HiveScene.scuffle) { [weak wasp] dx in wasp?.face(dx) }

        // Enough: they turn around and leave faster than they came.
        let away = CGPoint(x: field.x + side * CGFloat.random(in: 260...620), y: top + 60)
        let flee = SKAction.move(to: away, duration: 2.0)
        flee.timingMode = .easeIn
        steps.append(SKAction.run { [weak wasp] in wasp?.face(side * 10) })
        steps.append(SKAction.wait(forDuration: Double(i) * 0.05))
        steps.append(flee)
        steps.append(SKAction.fadeOut(withDuration: 0.2))
        wasp.run(SKAction.sequence(steps))
    }

    /// Guards from the Guard Posts go first, then those at the gate, then whoever is around.
    private func sendGuards(against count: Int, to field: CGPoint) {
        func rank(_ role: BeeNode.Role) -> Int {
            switch role {
            case .lookout: return 0
            case .sentry: return 1
            case .wander: return 2
            case .sleeper: return 3
            default: return 4
            }
        }
        let wanted = min(max(count + 1, 3), 9)
        let guards = bees.filter { !$0.isBusy && rank($0.role) < 4 }.sorted { rank($0.role) < rank($1.role) }.prefix(wanted)
        for (i, bee) in guards.enumerated() {
            let home = bee.position
            let homeHeight = bee.altitude
            bee.halt()
            bee.carry(nil)
            bee.alpha = 1
            bee.isBusy = true
            bee.speed = 1
            bee.route = []
            bee.target = nil
            let spot = place(i, of: guards.count, around: CGPoint(x: field.x, y: field.y - 8))
            let away = spot.x - home.x
            // They arrive together with the wasps, however far they have to come.
            let start = 0.7 + Double(i) * 0.08
            let trip = max(0.6, HiveScene.arrival - start)
            let rush = SKAction.move(to: spot, duration: trip)
            rush.timingMode = .easeInEaseOut
            var steps = [
                SKAction.wait(forDuration: start),
                SKAction.run { [weak bee] in
                    bee?.face(away)
                    bee?.set(.flying)
                    bee?.glide(cruise: 100, end: 72, duration: trip)
                },
                rush,
            ]
            steps += hops(around: field, from: spot, lasting: HiveScene.scuffle) { [weak bee] dx in bee?.face(dx) }
            // A moment of looking after them, then home.
            steps.append(SKAction.run { [weak bee] in bee?.face(spot.x - field.x) })
            steps.append(SKAction.wait(forDuration: 1))
            steps += flight(bee, from: spot, to: home, altitude: homeHeight)
            steps.append(finishErrand(bee))
            bee.run(SKAction.sequence(steps))
        }
    }

    /// Short darts back and forth around the middle of the scuffle, ending where they began.
    private func hops(around field: CGPoint, from start: CGPoint, lasting time: Double, turn: @escaping (CGFloat) -> Void) -> [SKAction] {
        let count = 9
        var steps: [SKAction] = []
        var here = start
        for i in 0..<count {
            let next = i == count - 1 ? start
                : CGPoint(x: field.x + CGFloat.random(in: -155...155), y: field.y + CGFloat.random(in: -58...58))
            let dx = next.x - here.x
            let dart = SKAction.move(to: next, duration: time / Double(count))
            dart.timingMode = .easeInEaseOut
            steps.append(SKAction.run { turn(dx) })
            steps.append(dart)
            here = next
        }
        return steps
    }

    private func scufflePuff(at p: CGPoint) {
        let puff = SKSpriteNode(texture: HiveTextures.puff, size: CGSize(width: 84, height: 84))
        puff.position = CGPoint(x: p.x, y: p.y + 80)
        puff.zPosition = HiveLayout.depth(p.y) + 1
        puff.alpha = 0.9
        puff.setScale(0.4)
        puff.zRotation = CGFloat.random(in: -0.6...0.6)
        puff.run(SKAction.sequence([
            SKAction.group([
                SKAction.scale(to: 1.35, duration: 0.45),
                SKAction.moveBy(x: 0, y: 16, duration: 0.45),
                SKAction.sequence([SKAction.wait(forDuration: 0.15), SKAction.fadeOut(withDuration: 0.3)]),
            ]),
            SKAction.removeFromParent(),
        ]))
        stage.addChild(puff)
    }

    /// Chips of wax fall off a chamber during the scuffle, lie on the ground, and float back
    /// into place once the wasps are gone.
    private func dropChips(from figure: StructureFigure) {
        let middle = figure.middle
        let roof = middle.y + figure.node.topHeight * 0.7
        let ground = middle.y - HiveLayout.front(figure.kind)
        for i in 0..<6 {
            let chip = SKSpriteNode(texture: HiveTextures.drop(.wax), size: CGSize(width: 22, height: 25))
            let start = CGPoint(x: middle.x + CGFloat(i - 3) * 17 + 8, y: roof + CGFloat.random(in: -14...10))
            let rest = CGPoint(x: middle.x + CGFloat(i - 3) * 38 + 19, y: ground - CGFloat.random(in: 0...26))
            chip.position = start
            chip.zPosition = HiveLayout.depth(rest.y)
            chip.alpha = 0
            let drop = SKAction.group([
                SKAction.moveTo(x: rest.x, duration: 0.6),
                SKAction.sequence([
                    SKAction.moveTo(y: start.y + 26, duration: 0.18), SKAction.moveTo(y: rest.y, duration: 0.42),
                ]),
                SKAction.rotate(byAngle: CGFloat.random(in: -5...5), duration: 0.6),
            ])
            let fallAt = HiveScene.arrival + 0.9 + Double(i) * 0.4
            let mendAt = 8.9 + Double(i) * 0.12
            let back = SKAction.move(to: start, duration: 0.6)
            back.timingMode = .easeInEaseOut
            chip.run(SKAction.sequence([
                SKAction.wait(forDuration: fallAt), SKAction.fadeIn(withDuration: 0.05), drop,
                SKAction.wait(forDuration: max(0, mendAt - fallAt - 0.65)),
                SKAction.group([back, SKAction.sequence([SKAction.wait(forDuration: 0.4), SKAction.fadeOut(withDuration: 0.2)])]),
                SKAction.removeFromParent(),
            ]))
            stage.addChild(chip)
        }
        let node = figure.node
        raidClock.run(SKAction.sequence([
            SKAction.wait(forDuration: 10),
            SKAction.run { [weak self, weak node] in
                guard let self, let node else { return }
                node.bounce(big: true)
                self.sparkle(at: CGPoint(x: node.position.x, y: node.position.y + node.topHeight * 0.6), reach: 120, count: 12)
            },
        ]))
    }
}
