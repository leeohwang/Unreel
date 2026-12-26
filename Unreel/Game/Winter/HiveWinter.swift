import SpriteKit
import UIKit

/// The cold over the hive's world: a pale blue cast on the ground, a thinner one over
/// everything, and a little snow. The snow belongs to the camera, so it falls over the
/// screen wherever the player looks and at any zoom.
final class WinterWeather: SKNode {
    /// Goes under the camera.
    let snow = SKEmitterNode()
    private let frost = SKSpriteNode(color: UIColor(red: 0.80, green: 0.90, blue: 1.00, alpha: 1), size: HiveLayout.worldSize)
    private let haze = SKSpriteNode(color: UIColor(red: 0.70, green: 0.84, blue: 1.00, alpha: 1), size: HiveLayout.worldSize)

    private static let flakes: CGFloat = 60
    private static let fallSpeed: CGFloat = 32

    override init() {
        super.init()
        // Between the ground (-1000) and the shadows (-500); and over the bees, under the night (500).
        frost.zPosition = -600
        haze.zPosition = 440
        for sheet in [frost, haze] {
            sheet.alpha = 0
            addChild(sheet)
        }

        snow.zPosition = 900
        snow.particleTexture = HiveTextures.glow
        snow.particleBirthRate = 0
        snow.particleSpeed = WinterWeather.fallSpeed
        snow.particleSpeedRange = 12
        snow.emissionAngle = -.pi / 2
        snow.emissionAngleRange = 0.5
        snow.particleScale = 0.15
        snow.particleScaleRange = 0.10
        snow.particleAlpha = 0.9
        snow.particleAlphaRange = 0.2
    }

    required init?(coder aDecoder: NSCoder) { fatalError("WinterWeather is only made in code") }

    func show(_ on: Bool, snows: Bool, over size: CGSize, animated: Bool) {
        fade(frost, to: on ? 0.55 : 0, animated)
        fade(haze, to: on ? 0.16 : 0, animated)
        guard on, snows else {
            // What is in the air still comes down.
            snow.particleBirthRate = 0
            return
        }
        fit(size)
        let seconds = fallTime(size)
        snow.particleBirthRate = WinterWeather.flakes / seconds
        snow.resetSimulation()
        // It has been snowing for a while.
        snow.advanceSimulationTime(TimeInterval(seconds))
    }

    /// The snow comes from just above the screen and is as wide as it.
    func fit(_ size: CGSize) {
        snow.position = CGPoint(x: 0, y: size.height / 2 + 20)
        snow.particlePositionRange = CGVector(dx: size.width * 1.2, dy: 0)
        snow.particleLifetime = fallTime(size)
    }

    private func fallTime(_ size: CGSize) -> CGFloat { (size.height + 60) / (WinterWeather.fallSpeed - 6) }

    private func fade(_ node: SKNode, to alpha: CGFloat, _ animated: Bool) {
        node.removeAllActions()
        if animated { node.run(SKAction.fadeAlpha(to: alpha, duration: 1.2)) } else { node.alpha = alpha }
    }
}

extension HiveScene {
    func showWinter(_ on: Bool, animated: Bool) {
        winter.show(on, snows: !isStill, over: size, animated: animated)
    }

    /// The cluster hugs the front of the Queen's Chamber in rings, each smaller and higher
    /// than the one below. Together they hold every bee the scene ever shows.
    private static let clusterRings: [(count: Int, width: CGFloat, depth: CGFloat)] = [
        (12, 156, 88), (10, 126, 68), (9, 94, 48), (7, 58, 30),
    ]

    /// They pull in close, so each takes less room than usual.
    static let clusterScale: CGFloat = 0.92

    /// The place of bee `index` in the cluster. Always the same one, from the middle outwards.
    func clusterSpot(_ index: Int) -> (point: CGPoint, altitude: CGFloat, faces: CGFloat) {
        guard let chamber = figures.values.first(where: { $0.kind == .queensChamber }) else { return (gatePoint, 0, 1) }
        let rings = HiveScene.clusterRings
        var place = index % rings.reduce(0) { $0 + $1.count }
        var level = 0
        while place >= rings[level].count {
            place -= rings[level].count
            level += 1
        }
        let ring = rings[level]
        // Half a step left of the middle, half a step right, one and a half left, and so on.
        let steps = CGFloat(place / 2) + 0.5
        let angle = (place % 2 == 0 ? -steps : steps) * .pi / CGFloat(ring.count)
        // A little out of line, so they look like a crowd.
        let shift = CGFloat((index * 7) % 5 - 2)
        let point = CGPoint(x: chamber.middle.x + sin(angle) * ring.width + shift * 1.5,
                            y: chamber.middle.y - cos(angle) * ring.depth)
        // Never higher than a small chamber's roof.
        let rise = min(20, chamber.node.topHeight * 0.22)
        return (point, CGFloat(level) * rise, angle < 0 ? 1 : -1)
    }
}
