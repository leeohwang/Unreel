import SpriteKit

/// One bee. The node itself stands on the ground (its position decides what it is in
/// front of); the picture is lifted above it when the bee is in the air.
final class BeeNode: SKNode {
    /// What a bee is for. The numbers keep bees with the same job apart.
    enum Role: Equatable {
        case wander
        /// At a structure being built, or a twig, pebble or leaf being cleared.
        case builder(UUID, Int)
        /// Up and down the landing board.
        case sentry(Int)
        /// On the lookout of a Guard Post.
        case lookout(UUID, Int)
        case nurse(Int)
        case fanner(Int)
        case carrier
        case sleeper(Int)
        /// In the winter cluster around the queen.
        case cluster(Int)
    }

    enum Motion {
        case still, walking, flying, fanning, asleep, shivering
    }

    static let usualScale: CGFloat = 1.15

    var role: Role = .wander
    /// On an errand that must be finished before the bee gets a new role.
    var isBusy = false
    /// Flying away for good (until its foraging team returns).
    var isLeaving = false
    /// The cells a wandering bee is walking over.
    var route: [Hex] = []
    /// Where a bee is going or has its place, so that others can keep clear of it.
    var target: CGPoint?

    private let shadow = SKSpriteNode(texture: HiveTextures.shadow, size: CGSize(width: 34, height: 15))
    private let lift = SKNode()
    private let picture: SKSpriteNode
    private var wings: [SKSpriteNode] = []
    private let cargo = SKSpriteNode(color: .clear, size: CGSize(width: 16, height: 18))
    private var facing: CGFloat = 1

    init(isQueen: Bool = false) {
        picture = isQueen
            ? SKSpriteNode(texture: HiveTextures.queen, size: HiveTextures.queenSize)
            : SKSpriteNode(texture: HiveTextures.bee, size: HiveTextures.beeSize)
        super.init()
        shadow.zPosition = -0.01
        shadow.alpha = 0.55
        addChild(shadow)
        addChild(lift)
        // The feet are near the bottom of the picture.
        picture.anchorPoint = CGPoint(x: 0.5, y: 0.1)
        lift.addChild(picture)

        cargo.isHidden = true
        cargo.position = CGPoint(x: 2, y: -7)
        cargo.zPosition = 0.004
        picture.addChild(cargo)

        if !(isQueen ? HiveTextures.hasQueenImage : HiveTextures.hasBeeImage) {
            for i in 0..<2 {
                let wing = SKSpriteNode(texture: HiveTextures.wing, size: CGSize(width: 18, height: 24))
                wing.anchorPoint = CGPoint(x: 0.5, y: 0.05)
                wing.position = CGPoint(x: (isQueen ? 9 : 5) - CGFloat(i) * 4, y: 23)
                wing.zPosition = i == 0 ? 0.002 : 0.001
                picture.addChild(wing)
                wings.append(wing)
            }
        }
        setScale(isQueen ? 1.35 : BeeNode.usualScale)
        set(.still)
    }

    required init?(coder aDecoder: NSCoder) { fatalError("BeeNode is only made in code") }

    /// Height above the ground.
    var altitude: CGFloat {
        get { lift.position.y }
        set {
            lift.removeAllActions()
            lift.position.y = newValue
        }
    }

    /// Turns the bee left or right, whichever way `dx` points.
    func face(_ dx: CGFloat) {
        guard abs(dx) > 1 else { return }
        facing = dx < 0 ? -1 : 1
        picture.xScale = facing
    }

    func carry(_ load: BeeLoad?) {
        cargo.isHidden = load == nil
        if let load { cargo.texture = HiveTextures.drop(load) }
    }

    /// Stops everything the bee is doing, picture included.
    func halt() {
        removeAllActions()
        lift.removeAllActions()
        set(.still)
    }

    func set(_ motion: Motion) {
        picture.removeAllActions()
        picture.position = .zero
        picture.zRotation = 0
        picture.yScale = 1
        picture.xScale = facing
        for (i, wing) in wings.enumerated() {
            wing.removeAllActions()
            wing.yScale = 1
            let inAir = motion == .flying || motion == .fanning
            wing.zRotation = (inAir ? 0.35 : 1.15) + CGFloat(i) * 0.28
            guard inAir else { continue }
            let beat = motion == .fanning ? 0.04 : 0.06
            wing.run(SKAction.repeatForever(SKAction.sequence([
                SKAction.scaleY(to: 0.35, duration: beat),
                SKAction.scaleY(to: 1, duration: beat),
            ])))
        }
        switch motion {
        case .still:
            break
        case .walking:
            picture.run(BeeNode.waddle)
        case .flying:
            picture.run(BeeNode.hover)
        case .fanning:
            picture.zRotation = -0.12 * facing
        case .asleep:
            picture.run(BeeNode.breathe)
        case .shivering:
            picture.run(BeeNode.shiver)
        }
    }

    /// A short pat with the head and front legs, for building.
    func pat() {
        let dip = SKAction.sequence([
            SKAction.rotate(toAngle: -0.28 * facing, duration: 0.09),
            SKAction.rotate(toAngle: 0, duration: 0.12),
        ])
        picture.run(dip)
    }

    /// Climbs, cruises and comes down to `end` over a flight of `duration`.
    func glide(cruise: CGFloat, end: CGFloat, duration: TimeInterval) {
        lift.removeAllActions()
        let up = SKAction.moveTo(y: cruise, duration: duration * 0.35)
        up.timingMode = .easeOut
        let down = SKAction.moveTo(y: end, duration: duration * 0.35)
        down.timingMode = .easeInEaseOut
        lift.run(SKAction.sequence([up, SKAction.wait(forDuration: duration * 0.3), down]))
    }

    private static let waddle = SKAction.repeatForever(SKAction.sequence([
        SKAction.group([SKAction.moveBy(x: 0, y: 1.6, duration: 0.11), SKAction.rotate(toAngle: 0.05, duration: 0.11)]),
        SKAction.group([SKAction.moveBy(x: 0, y: -1.6, duration: 0.11), SKAction.rotate(toAngle: -0.05, duration: 0.11)]),
    ]))
    private static let hover = SKAction.repeatForever(SKAction.sequence([
        SKAction.moveBy(x: 0, y: 4, duration: 0.32), SKAction.moveBy(x: 0, y: -4, duration: 0.32),
    ]))
    /// Flight muscles at work without the wings: how bees keep warm.
    private static let shiver = SKAction.repeatForever(SKAction.sequence([
        SKAction.repeat(SKAction.sequence([
            SKAction.rotate(toAngle: 0.04, duration: 0.06), SKAction.rotate(toAngle: -0.04, duration: 0.06),
        ]), count: 5),
        SKAction.rotate(toAngle: 0, duration: 0.06), SKAction.wait(forDuration: 0.5),
    ]))
    private static let breathe = SKAction.repeatForever(SKAction.sequence([
        SKAction.scaleY(to: 1.07, duration: 1.7), SKAction.scaleY(to: 0.97, duration: 1.9),
    ]))
}
