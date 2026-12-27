import SpriteKit

/// The Undertakers at the rocks, and a Builder at the ruins. Hauling rubbish out is an Undertaker's job, but a rock is too
/// big for her: she flies up to it, beats at it with her hands, gets nowhere and tries another.
/// A Builder does the same with her hammer at an old chamber in ruins.
/// Nothing comes of it in the game. It points the player to what only they can have cleared away.
extension HiveScene {
    /// How far to the side of a thing's middle she hovers, so that her hands reach it.
    private static func reach(_ figure: TwigFigure) -> CGFloat {
        switch figure.look {
        case 3: return 74
        case 4: return 90
        case 5: return 100
        case 6: return 84
        default: return 46
        }
    }

    /// A place to work at a rock from, and the free cell she comes and goes by.
    struct RockSpot {
        var id: UUID
        var point: CGPoint
        var cell: Hex
        /// Towards the rock.
        var faces: CGFloat
    }

    /// The things nobody is working on yet that are for a bee of this role: ruins for a Builder,
    /// everything else for an Undertaker, big rocks first. Each with its best side.
    func rockSpots(for role: BeeNode.Role) -> [RockSpot] {
        let waiting = (snapshot?.twigs ?? []).filter { $0.progress == nil && $0.isRuin == (role == .mender) }
        return (waiting.filter(\.isBig) + waiting.filter { !$0.isBig }).compactMap { twig in
            guard let figure = twigs[twig.id] else { return nil }
            let middle = figure.middle
            // From the side towards the queen, where the player looks; from the other one if that is built up.
            let inner: CGFloat = middle.x > 0 ? -1 : 1
            for side in [inner, -inner] {
                let point = CGPoint(x: middle.x + side * HiveScene.reach(figure), y: middle.y - 8)
                let beside = CGPoint(x: middle.x + side * (figure.halfWidth + HiveLayout.cellWidth / 2), y: middle.y - 8)
                let cell = HiveLayout.hex(at: beside)
                if map.isFree(cell) { return RockSpot(id: twig.id, point: point, cell: cell, faces: -side) }
            }
            return nil
        }
    }

    /// Which one a bee tries next: nearly always a big rock, not the one she just gave up on,
    /// and not one another bee is at.
    private func nextRock(for bee: BeeNode) -> RockSpot? {
        let spots = rockSpots(for: bee.role)
        let taken = Set(bees.filter { $0 !== bee }.compactMap(\.rock))
        let open = spots.filter { !taken.contains($0.id) }
        let fresh = open.filter { $0.id != bee.rock }
        let choices = fresh.isEmpty ? open : fresh
        let big = choices.filter { twigs[$0.id]?.isBig == true }
        guard !big.isEmpty, Int.random(in: 0..<6) != 0 else { return choices.randomElement() }
        // Mostly the ones closest to the queen, where the player is looking.
        let near = big.sorted { hypot($0.point.x, $0.point.y) < hypot($1.point.x, $1.point.y) }.prefix(3)
        return Int.random(in: 0..<4) == 0 ? big.randomElement() : near.randomElement()
    }

    /// Up to a rock, a few rounds of blows at it, a rest between them, and away again.
    func strain(_ bee: BeeNode) -> [SKAction]? {
        guard let spot = nextRock(for: bee) else {
            bee.rock = nil
            return nil
        }
        bee.rock = spot.id
        bee.target = spot.point
        let away = HiveLayout.point(spot.cell)
        // Low, with her hands at the height of the rock.
        let low: CGFloat = 9
        // Where her hands or her mallet end up.
        let arm = bee.role == .mender ? CGPoint(x: 41, y: 30) : CGPoint(x: 30, y: 37)
        let hit = CGPoint(x: spot.point.x + spot.faces * arm.x, y: spot.point.y + arm.y)
        var steps = drift(bee, to: spot.point, altitude: low, by: spot.cell)
        for round in 0..<2 {
            steps.append(SKAction.run { [weak bee] in
                // Her hands stay out between the rounds.
                if round == 0 { bee?.set(.flying) }
                bee?.face(spot.faces * 10)
            })
            steps.append(pause(0.25, 0.5))
            for _ in 0..<Int.random(in: 3...5) {
                steps.append(SKAction.run { [weak self, weak bee] in
                    bee?.strike { [weak self] in self?.knock(spot.id, at: hit, toward: spot.faces) }
                })
                steps.append(SKAction.wait(forDuration: BeeNode.strikeTime + Double.random(in: 0.05...0.18)))
            }
            // It hasn't moved. A look over her shoulder: is anybody going to help?
            steps.append(pause(0.3, 0.5))
            steps.append(SKAction.run { [weak bee] in bee?.face(-spot.faces * 10) })
            steps.append(pause(0.9, 1.5))
            if round == 0 {
                steps.append(SKAction.run { [weak bee] in bee?.face(spot.faces * 10) })
                steps.append(pause(0.3, 0.6))
            }
        }
        steps.append(SKAction.run { [weak bee] in
            // She picks her things up again, and others may have the place.
            bee?.set(.flying)
            bee?.target = away
        })
        steps += drift(bee, from: spot.point, to: away, altitude: 36)
        steps.append(pause(0.8, 2))
        return steps
    }

    /// A blow lands: the rock shudders but stays where it is, and a few chips fly.
    private func knock(_ id: UUID, at hit: CGPoint, toward way: CGFloat) {
        guard let figure = twigs[id] else { return }
        figure.shudder(way)
        chips(at: hit, depth: figure.node.zPosition + 0.05, away: -way, count: figure.isBig ? 3 : 1)
    }

    /// Crumbs of stone.
    func chips(at p: CGPoint, depth: CGFloat, away: CGFloat, count: Int, reach: CGFloat = 22) {
        for _ in 0..<count {
            let chip = SKSpriteNode(texture: HiveTextures.obstacle(1), size: CGSize(width: 20, height: 24))
            // Darker than the comb, or nobody would see them.
            chip.color = UIColor(red: 0.27, green: 0.23, blue: 0.22, alpha: 1)
            chip.colorBlendFactor = 0.6
            chip.position = p
            chip.zPosition = depth
            let dx = (away == 0 ? CGFloat.random(in: -1...1) : away * CGFloat.random(in: 0.2...1)) * reach
            let up = SKAction.moveBy(x: dx * 0.5, y: CGFloat.random(in: 8...18), duration: 0.16)
            up.timingMode = .easeOut
            let fall = SKAction.moveBy(x: dx * 0.5, y: -44, duration: 0.36)
            fall.timingMode = .easeIn
            chip.run(SKAction.sequence([
                up, SKAction.group([fall, SKAction.fadeOut(withDuration: 0.36)]), SKAction.removeFromParent(),
            ]))
            stage.addChild(chip)
        }
    }

    /// The player has sent builders to a rock, or it is gone: whoever was at it leaves it to them.
    func rocksChanged() {
        let waiting = Set((snapshot?.twigs ?? []).filter { $0.progress == nil }.map(\.id))
        for bee in bees where !bee.isBusy {
            switch bee.role {
            case .heaver, .mender: break
            default: continue
            }
            guard let rock = bee.rock, !waiting.contains(rock) else { continue }
            begin(bee)
        }
    }
}
