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
        /// Struggling with a rock or a ruin that only the player can send builders to (HiveRocks.swift).
        case heaver(Int)
        /// A Builder of a team that has nothing to do.
        case offDuty(Int)
    }

    enum Motion {
        case still, walking, flying, fanning, asleep, shivering
    }

    /// Bare hands at a rock or a ruin, or the mallet at a building site.
    enum RockPose: String {
        case windup, swing
    }

    static let usualScale: CGFloat = 1.15

    var role: Role = .wander { didSet { dress() } }
    /// What she does for a living. It shows while she is off duty: out for a walk, asleep, or on a trip.
    var trade: BeeLook = .forager { didSet { dress() } }
    /// On an errand that must be finished before the bee gets a new role.
    var isBusy = false
    /// Flying away for good (until its foraging team returns).
    var isLeaving = false
    /// The cells a wandering bee is flying over.
    var route: [Hex] = []
    /// The rock she is at, or gave up on last.
    var rock: UUID?
    /// Where a bee is going or has its place, so that others can keep clear of it.
    var target: CGPoint?

    private let shadow = SKSpriteNode(texture: HiveTextures.shadow, size: CGSize(width: 40, height: 17))
    private let lift = SKNode()
    private let picture: SKSpriteNode
    private let isQueen: Bool
    private var motion = Motion.still
    private var pose: RockPose?
    private var wings: [SKSpriteNode] = []
    private var fold: CGFloat = 0.35
    private var stroke: TimeInterval = 0.06
    private let cargo = SKSpriteNode(color: .clear, size: CGSize(width: 16, height: 18))
    private var facing: CGFloat = 1
    /// On a slow, curved flight, where she looks wherever the curve takes her.
    private var isDrifting = false
    private var lastX: CGFloat = 0
    /// Sideways speed in points a second, evened out over a few frames.
    private var drift: CGFloat = 0

    init(isQueen: Bool = false) {
        self.isQueen = isQueen
        picture = SKSpriteNode(texture: HiveTextures.bee(isQueen ? .queen : .forager), size: HiveTextures.beeSize)
        super.init()
        shadow.zPosition = -0.01
        shadow.alpha = 0.55
        addChild(shadow)
        addChild(lift)
        picture.anchorPoint = HiveTextures.beeFeet
        lift.addChild(picture)

        cargo.isHidden = true
        cargo.zPosition = 0.004
        picture.addChild(cargo)

        // Behind the body, each turning around its own root.
        for _ in 0..<2 {
            let wing = SKSpriteNode(color: .clear, size: HiveTextures.beeSize)
            picture.addChild(wing)
            wings.append(wing)
        }
        setScale(isQueen ? 1.4 : BeeNode.usualScale)
        set(.still)
    }

    required init?(coder aDecoder: NSCoder) { fatalError("BeeNode is only made in code") }

    /// The outfit of the job she is at right now.
    var look: BeeLook {
        if isQueen { return .queen }
        switch role {
        case .builder, .offDuty: return .builder
        case .sentry, .lookout: return .guardBee
        case .nurse: return .nurse
        case .fanner: return .fanner
        case .carrier: return .receiver
        case .heaver: return .undertaker
        // A Builder in the air without work means that a team is free, so nobody else goes about as one.
        case .wander: return trade == .builder ? .forager : trade
        case .sleeper, .cluster: return trade
        }
    }

    /// In the winter cluster there is no room for spread wings.
    private var isTucked: Bool {
        switch role {
        case .cluster: return true
        default: return false
        }
    }

    private func dress() {
        let texture = pose.flatMap { HiveTextures.striking(look, $0) } ?? HiveTextures.bee(look, asleep: motion == .asleep)
        guard picture.texture !== texture || wings.first?.texture == nil else { return }
        picture.texture = texture
        for (wing, own) in zip(wings, HiveTextures.wings(look, asleep: motion == .asleep)) {
            wing.texture = own.texture
            wing.anchorPoint = own.root
            wing.position = CGPoint(x: (own.root.x - HiveTextures.beeFeet.x) * HiveTextures.beeSize.width,
                                    y: (own.root.y - own.drop - HiveTextures.beeFeet.y) * HiveTextures.beeSize.height)
            // The far wing always behind the near one, and both under what she carries.
            wing.zPosition = own.isInFront ? 0.002 : (wing === wings.first ? -0.001 : -0.002)
            fold = own.fold
            stroke = own.stroke
        }
        // In front of her hands; the Receiver's are around her pot.
        cargo.position = look == .receiver ? CGPoint(x: 10, y: 44) : CGPoint(x: 21, y: 27)
    }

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
        if motion == .flying { picture.zRotation = -0.14 * facing }
    }

    /// Turns in mid-air as smoothly as on a slow flight, without starting her hovering over.
    func turn(_ dx: CGFloat) {
        guard abs(dx) > 1 else { return }
        facing = dx < 0 ? -1 : 1
        picture.run(SKAction.scaleX(to: facing, duration: 0.16), withKey: "turn")
    }

    /// Every frame: the shadow fades as she climbs, and on a slow flight she turns and leans with the curve.
    func followFlight(_ seconds: CGFloat) {
        let high = min(max(lift.position.y, 0), 130) / 130
        shadow.alpha = 0.55 - 0.35 * high
        shadow.setScale(1 - 0.4 * high)
        guard isDrifting, seconds > 0 else { return }
        drift += ((position.x - lastX) / seconds - drift) * min(1, seconds * 5)
        lastX = position.x
        let way: CGFloat = drift < 0 ? -1 : 1
        if abs(drift) > 7, way != facing {
            facing = way
            picture.run(SKAction.scaleX(to: way, duration: 0.16), withKey: "turn")
        }
        picture.zRotation = -min(abs(drift) / 380, 0.16) * facing
    }

    /// Takes off on a slow flight, or picks one up in mid-air without missing a beat.
    func startDrift(cruise: CGFloat, end: CGFloat, duration: TimeInterval) {
        if motion != .flying { set(.flying) }
        if !isDrifting {
            isDrifting = true
            drift = 0
        }
        lastX = position.x
        glide(cruise: cruise, end: end, duration: duration)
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

    /// Drops what she is doing and waits where she is: hovering if she is in the air, never hung up there.
    func standBy() {
        halt()
        if altitude > 2 { set(.flying) }
    }

    func set(_ motion: Motion) {
        self.motion = motion
        pose = nil
        isDrifting = false
        dress()
        picture.removeAllActions()
        picture.position = .zero
        picture.zRotation = 0
        picture.yScale = 1
        picture.xScale = facing
        for (i, wing) in wings.enumerated() {
            wing.removeAllActions()
            wing.yScale = 1
            let inAir = motion == .flying || motion == .fanning
            // Spread in the air, folded down behind her back on the ground.
            // Where bees stand shoulder to shoulder they are drawn in, off the bee next to her.
            wing.zRotation = inAir ? 0 : fold
            wing.xScale = !inAir && isTucked ? 0.7 : 1
            guard inAir else { continue }
            let down = SKAction.scaleY(to: 0.45, duration: stroke), up = SKAction.scaleY(to: 1, duration: stroke)
            down.timingMode = .easeInEaseOut
            up.timingMode = .easeInEaseOut
            wing.run(SKAction.repeatForever(SKAction.sequence([down, up])))
        }
        switch motion {
        case .still:
            break
        case .walking:
            picture.run(BeeNode.waddle)
        case .flying:
            // Leaning into it.
            picture.zRotation = -0.14 * facing
            picture.run(BeeNode.hover())
        case .fanning:
            picture.zRotation = -0.12 * facing
        case .asleep:
            picture.run(BeeNode.breathe)
        case .shivering:
            picture.run(BeeNode.shiver)
        }
    }

    static let strikeTime: TimeInterval = 0.62

    /// The Undertaker: both hands up high, then down on the rock with all her weight. A Builder at work does it with the mallet.
    func strike(onHit: @escaping () -> Void) {
        func show(_ next: RockPose) -> SKAction {
            SKAction.run { [weak self] in
                self?.pose = next
                self?.dress()
            }
        }
        let back = SKAction.rotate(toAngle: 0.16 * facing, duration: 0.24)
        back.timingMode = .easeOut
        let down = SKAction.rotate(toAngle: -0.34 * facing, duration: 0.08)
        down.timingMode = .easeIn
        let rest = SKAction.rotate(toAngle: -0.14 * facing, duration: 0.16)
        rest.timingMode = .easeInEaseOut
        picture.run(SKAction.sequence([
            show(.windup), back, SKAction.wait(forDuration: 0.06), show(.swing), down, SKAction.run(onHit),
            SKAction.wait(forDuration: 0.08), rest,
        ]), withKey: "strike")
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
    /// Gently up and down. Each bee has her own rhythm, so they never bob together.
    private static func hover() -> SKAction {
        let time = Double.random(in: 0.7...1.05)
        let up = SKAction.moveBy(x: 0, y: 5, duration: time), down = SKAction.moveBy(x: 0, y: -5, duration: time)
        up.timingMode = .easeInEaseOut
        down.timingMode = .easeInEaseOut
        return SKAction.repeatForever(SKAction.sequence([up, down]))
    }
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
