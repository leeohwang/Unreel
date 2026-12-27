import SpriteKit
import UIKit

/// The bees and their jobs. Each bee plans one short round of actions at a time and
/// then asks for the next one, so a change in the hive shows within seconds and
/// almost nothing has to be worked out per frame. They are in the air nearly all the time,
/// and land only to go into a building or to do a job that is done standing. The ways
/// they take, around the buildings, come from `map`, which is made again whenever
/// something on the comb is built, moved or cleared.
extension HiveScene {
    private static let mostBees = 24
    private static let walkSpeed: CGFloat = 38
    /// With nothing to do but look around.
    private static let driftSpeed: CGFloat = 44
    /// With something to do.
    static let errandSpeed: CGFloat = 105
    /// To the meadow and back, and in a fight.
    static let fastSpeed: CGFloat = 160
    private static let beesPerTrip = 3

    /// Called every frame while the hive shows.
    func updateBees(_ seconds: CGFloat) {
        guard snapshot != nil else { return }
        showPendingEvents()
        if needsRoster {
            needsRoster = false
            fillRoster()
        }
        for bee in bees {
            bee.zPosition = HiveLayout.depth(bee.position.y)
            bee.followFlight(seconds)
        }
        if let queen {
            queen.zPosition = HiveLayout.depth(queen.position.y)
            queen.followFlight(seconds)
        }
        for wasp in wasps { wasp.zPosition = HiveLayout.depth(wasp.position.y) }
    }

    // MARK: Who does what

    /// The jobs there are for the bees at home right now, most important first.
    private func jobs(for hive: HiveSnapshot) -> [BeeNode.Role] {
        var left = min(max(hive.bees, 0), HiveScene.mostBees)
        let isLarge = left >= 16
        var roles: [BeeNode.Role] = []
        func add(_ role: BeeNode.Role) {
            guard left > 0 else { return }
            roles.append(role)
            left -= 1
        }

        if hive.isWintering {
            // Nobody works and nobody is out: they all keep the queen warm.
            for i in 0..<left { add(.cluster(i)) }
            return roles
        }
        let sites = hive.items.filter { $0.progress != nil }.map(\.id) + hive.twigs.filter { $0.progress != nil }.map(\.id)
        for site in sites { for i in 0..<(left > 8 ? 3 : 2) { add(.builder(site, i)) } }
        if hive.isAsleep {
            var i = 0
            while left > 0 {
                add(.sleeper(i))
                i += 1
            }
            return roles
        }
        add(.sentry(0))
        // As long as something lies about that nobody has been sent to clear.
        let hasRubbish = hive.twigs.contains { $0.progress == nil }
        let hasRuins = hive.twigs.contains { $0.progress == nil && $0.isRuin }
        if hasRubbish { add(.heaver(0)) }
        if hasRuins { add(.heaver(1)) }
        // Next to a bee that gets nowhere, one that could do it: every free team shows.
        for i in 0..<hive.freeBuilders { add(.offDuty(i)) }
        let posts = hive.built(.guardPost)
        for post in posts { add(.lookout(post.id, 0)) }
        if hive.level(.ripeningGallery) > 0 {
            add(.fanner(0))
            if hive.hasNectar {
                add(.carrier)
                if isLarge { add(.carrier) }
            }
        }
        if hive.level(.broodNursery) > 0 { add(.nurse(0)) }
        if isLarge {
            add(.sentry(1))
            if hasRubbish, !hasRuins { add(.heaver(1)) }
            if hive.level(.ripeningGallery) > 0 { add(.fanner(1)) }
            if hive.level(.broodNursery) > 0 { add(.nurse(1)) }
        }
        // Foragers on a trip are not at home.
        left = max(0, left - hive.trips.count * HiveScene.beesPerTrip)
        while left > 0 { add(.wander) }
        return roles
    }

    /// Gives every free bee a job: keeps those already doing it, moves the others,
    /// and lets bees come or go when the number changed.
    private func fillRoster() {
        guard let snapshot else { return }
        var open = jobs(for: snapshot)
        // Bees on an errand join the wanderers when they are done.
        for _ in bees.filter({ $0.isBusy && !$0.isLeaving }) {
            if let last = open.last, last == .wander { open.removeLast() }
        }
        var free: [BeeNode] = []
        for bee in bees where !bee.isBusy {
            if let i = open.firstIndex(of: bee.role) { open.remove(at: i) } else { free.append(bee) }
        }
        for role in open {
            if let bee = takeFree(from: &free, for: role) {
                bee.role = role
                if snapshot.reduceMotion { settle(bee) }
                begin(bee)
            } else {
                let bee = newBee(role)
                if !hasPlacedBees || snapshot.reduceMotion {
                    settle(bee)
                } else {
                    // A bee that comes later steps out of the Queen's Chamber.
                    bee.position = doorPoint(.queensChamber)
                    bee.alpha = 0
                    bee.run(SKAction.fadeIn(withDuration: 0.4))
                }
                begin(bee)
            }
        }
        for bee in free { dismiss(bee) }
        hasPlacedBees = true
    }

    /// The bee that takes over a job. Work for builders goes to the Builders who had none, and back,
    /// so the player sees the free one set off.
    private func takeFree(from free: inout [BeeNode], for role: BeeNode.Role) -> BeeNode? {
        switch role {
        case .builder, .offDuty:
            if let i = free.lastIndex(where: { $0.look == .builder }) { return free.remove(at: i) }
        default:
            // The others leave the Builders for later in the list.
            if let i = free.lastIndex(where: { $0.look != .builder }) { return free.remove(at: i) }
        }
        return free.popLast()
    }

    func newBee(_ role: BeeNode.Role) -> BeeNode {
        let bee = BeeNode()
        bee.trade = nextTrade()
        bee.role = role
        bee.speed = pace
        bees.append(bee)
        stage.addChild(bee)
        return bee
    }

    /// The trade a new bee gets, so that those on screen stand for the whole colony. Rare jobs
    /// get more than their share: otherwise the one undertaker would never be seen.
    private func nextTrade() -> BeeLook {
        func need(_ role: BeeRole) -> Double {
            let have = bees.filter { $0.trade == BeeLook(role) }.count
            return Double(snapshot?.trades[role] ?? 0).squareRoot() / Double(2 * have + 1)
        }
        // In a fixed order, so a tie always goes the same way.
        guard let role = BeeRole.allCases.max(by: { need($0) < need($1) }), need(role) > 0 else { return .forager }
        return BeeLook(role)
    }

    /// The colony has other jobs than before: the bees dress for them.
    func tradesChanged() {
        let all = bees
        bees = []
        for bee in all {
            if !bee.isBusy { bee.trade = nextTrade() }
            bees.append(bee)
        }
    }

    private func dismiss(_ bee: BeeNode) {
        bees.removeAll { $0 === bee }
        bee.standBy()
        bee.run(SKAction.sequence([SKAction.fadeOut(withDuration: 0.4), SKAction.removeFromParent()]))
    }

    private var pace: CGFloat { CGFloat(min(max(snapshot?.pace ?? 1, 0.8), 1.7)) }
    var isStill: Bool { snapshot?.reduceMotion == true }

    /// Starts every bee's round again, after the speed or Reduce Motion changed.
    func restartBees() {
        for bee in bees {
            bee.speed = pace
            // With Reduce Motion on, errands are cut short.
            if isStill, bee.isLeaving {
                dismiss(bee)
                continue
            }
            if isStill { bee.isBusy = false }
            if !bee.isBusy {
                if isStill { settle(bee) }
                begin(bee)
            }
        }
    }

    // MARK: Where things are

    /// One finished structure of a kind; any of them when there are several.
    private func anyFigure(_ kind: StructureKind) -> StructureFigure? {
        let built = snapshot?.built(kind) ?? []
        if let item = built.randomElement() { return figures[item.id] }
        return figures.values.first { $0.kind == kind }
    }

    /// The first finished structure of a kind, always the same one.
    private func mainFigure(_ kind: StructureKind) -> (id: UUID, figure: StructureFigure)? {
        guard let id = (snapshot?.built(kind).first ?? snapshot?.items.first { $0.kind == kind })?.id,
              let figure = figures[id] else { return nil }
        return (id, figure)
    }

    /// The free cell in front of a structure or, when it is walled in, its front edge.
    private func doorPoint(of id: UUID, _ figure: StructureFigure) -> CGPoint {
        if let door = map.door(of: id) { return HiveLayout.point(door) }
        return CGPoint(x: figure.middle.x, y: figure.middle.y - HiveLayout.front(figure.kind))
    }

    /// The door of the main structure of a kind, or the gate when there is none.
    private func doorPoint(_ kind: StructureKind) -> CGPoint {
        guard let main = mainFigure(kind) else { return gatePoint }
        return doorPoint(of: main.id, main.figure)
    }

    /// The door of any structure of a kind, for bees that carry things.
    private func someDoor(_ kind: StructureKind) -> CGPoint {
        guard let item = snapshot?.built(kind).randomElement(), let figure = figures[item.id] else { return doorPoint(kind) }
        return doorPoint(of: item.id, figure)
    }

    /// Where a bee disappears into the main structure of a kind.
    private func threshold(_ kind: StructureKind) -> CGPoint {
        guard let main = mainFigure(kind) else { return gatePoint }
        return threshold(of: main.id, main.figure)
    }

    /// Where a bee disappears into a structure: between its middle and its door.
    private func threshold(of id: UUID, _ figure: StructureFigure) -> CGPoint {
        let door = doorPoint(of: id, figure), middle = figure.middle
        let x = middle.x + (door.x - middle.x) * 0.6
        return CGPoint(x: x, y: min(middle.y + (door.y - middle.y) * 0.6, middle.y - 4))
    }

    /// The middle, half width and height of something builders work on.
    private func workplace(_ id: UUID) -> (middle: CGPoint, half: CGFloat, top: CGFloat)? {
        if let figure = figures[id] { return (figure.middle, HiveLayout.halfWidth(figure.kind), figure.node.topHeight) }
        if let twig = twigs[id] { return (twig.middle, twig.isBig ? twig.halfWidth : 70, twig.topHeight) }
        return nil
    }

    // MARK: Where each job is done

    /// The spot and height of a bee at its job, and which way it looks.
    private func post(_ role: BeeNode.Role) -> (point: CGPoint, altitude: CGFloat, faces: CGFloat) {
        switch role {
        case .offDuty:
            return (clearSpot(in: idleCells, for: nil).point, isStill ? 0 : 42, Bool.random() ? 1 : -1)
        case .wander, .carrier:
            // In the air, except with Reduce Motion, where nobody hangs still in mid-air.
            return (clearSpot(in: map.strollCells, for: nil).point, isStill ? 0 : 42, Bool.random() ? 1 : -1)
        case .builder(let id, let i):
            let spot = workSpot(on: id, i)
            return (spot.point, isStill ? 0 : spot.altitude, (workplace(id)?.middle.x ?? spot.point.x) - spot.point.x)
        case .sentry(let i):
            let gate = gatePoint
            return (CGPoint(x: gate.x + (i == 0 ? -46 : 46), y: gate.y - 34 - CGFloat(i) * 12), isStill ? 0 : 30, i == 0 ? 1 : -1)
        case .lookout(let id, let i):
            guard let figure = figures[id] else { return (gatePoint, 0, 1) }
            // On the platform. Standing a little in front of the middle, the guard draws over the wax.
            let k = HiveLayout.artScale(.guardPost)
            let high = HiveStructureArt.lookout(level: figure.node.level) * k
            return (CGPoint(x: figure.middle.x, y: figure.middle.y - 2 - CGFloat(i)), high + 1, i == 0 ? 1 : -1)
        case .nurse(let i):
            let door = doorPoint(.broodNursery)
            return (CGPoint(x: door.x + (i == 0 ? 24 : -24), y: door.y - 5), 0, i == 0 ? -1 : 1)
        case .fanner(let i):
            guard let gallery = mainFigure(.ripeningGallery)?.figure.middle else { return (gatePoint, 0, 1) }
            let k = HiveLayout.artScale(.ripeningGallery)
            return (CGPoint(x: gallery.x + (i == 0 ? -48 : 48) * k, y: gallery.y - 27 * k), 21 * k, i == 0 ? 1 : -1)
        case .sleeper(let i):
            let cells = map.sleepCells
            guard !cells.isEmpty else { return (gatePoint, 0, 1) }
            let p = HiveLayout.point(cells[i % cells.count])
            // A little out of line, so they don't look parked.
            let shift = CGFloat((i * 7) % 5 - 2)
            return (CGPoint(x: p.x + shift * 5, y: p.y + shift * 2 - 6), 0, i % 2 == 0 ? 1 : -1)
        case .cluster(let i):
            return clusterSpot(i)
        case .heaver:
            let spots = rockSpots(for: role)
            var i = 0
            if case .heaver(let number) = role { i = number }
            guard !spots.isEmpty else { return post(.wander) }
            let spot = spots[i % spots.count]
            return (spot.point, isStill ? 0 : 9, spot.faces)
        }
    }

    /// Puts a bee where its job is, without the trip there.
    private func settle(_ bee: BeeNode) {
        bee.halt()
        let place = post(bee.role)
        bee.position = place.point
        bee.altitude = place.altitude
        bee.face(place.faces * 10)
        bee.route = []
        bee.target = place.point
        bee.alpha = 1
        bee.setScale(HiveScene.scale(of: bee.role))
        bee.carry(nil)
    }

    private static func scale(of role: BeeNode.Role) -> CGFloat {
        switch role {
        case .cluster: return clusterScale
        // A guard is as wide as the platform she stands on.
        case .lookout: return BeeNode.usualScale * 0.84
        default: return BeeNode.usualScale
        }
    }

    private func workSpot(on id: UUID, _ index: Int) -> (point: CGPoint, altitude: CGFloat) {
        guard let site = workplace(id) else { return (gatePoint, 0) }
        let k = site.half / 110
        let isSmall = figures[id] == nil && twigs[id]?.isBig != true
        // Each builder has its own part of the site: the middle, the left or the right.
        // At least a bee's width apart, or they would hide the site and each other.
        let aside = isSmall ? 68 * k : max(92, 68 * k)
        let part: CGFloat = [0, -aside, aside][index % 3]
        let x = part + CGFloat.random(in: -14...14) * k
        // Along the front edge of the base, so the bee is never behind the building.
        let y = -58 + max(0, min(abs(x) / k, 90) - 55)
        // Not so high that the mallet comes down on air above the scaffolding.
        let high = isSmall ? CGFloat.random(in: 4...14) : CGFloat.random(in: 12...max(20, max(site.top, 50) * 0.35 + 12))
        return (CGPoint(x: site.middle.x + x, y: site.middle.y + y * k), high)
    }

    private func jitter(_ p: CGPoint, _ reach: CGFloat) -> CGPoint {
        CGPoint(x: p.x + CGFloat.random(in: -reach...reach), y: p.y + CGFloat.random(in: -reach...reach) * 0.6)
    }

    /// A spot on one of `cells` that no other bee stands on or is going to, or else the freest one found.
    private func clearSpot(in cells: [Hex], for bee: BeeNode?) -> (point: CGPoint, cell: Hex) {
        var best = (point: gatePoint, cell: Balance.gate)
        var bestRoom: CGFloat = -1
        for _ in 0..<12 {
            guard let cell = cells.randomElement() else { break }
            let middle = HiveLayout.point(cell)
            let spot = CGPoint(x: middle.x + CGFloat.random(in: -14...14), y: middle.y + CGFloat.random(in: -7...7))
            var room: CGFloat = 9
            for other in bees where other !== bee {
                let there = other.target ?? other.position
                // In bee sizes, as seen on screen.
                room = min(room, hypot((there.x - spot.x) / 58, (there.y - spot.y) / 46))
            }
            if let queen {
                // Nobody in the middle of her wings, which are wide.
                let there = queen.target ?? queen.position
                room = min(room, hypot((there.x - spot.x) / 100, (there.y - spot.y) / 72))
            }
            if room > bestRoom { (best, bestRoom) = ((spot, cell), room) }
            if room >= 2.2 { break }
        }
        return best
    }

    /// Something on the comb is new, gone or in another place. Bees whose job moved, or
    /// whose way is blocked now, start over from where they are; the others carry on.
    func layoutChanged(_ changed: Set<UUID>) {
        for bee in bees where !bee.isBusy {
            let startsOver: Bool
            switch bee.role {
            case .wander, .offDuty:
                startsOver = !map.isFree(HiveLayout.hex(at: bee.target ?? bee.position)) || bee.route.contains { !map.isFree($0) }
            case .builder(let id, _), .lookout(let id, _):
                startsOver = changed.contains(id)
            case .nurse, .fanner, .sleeper, .cluster:
                startsOver = bee.target.map { $0 != post(bee.role).point } ?? false
            case .carrier:
                startsOver = changed.contains { id in
                    guard let kind = figures[id]?.kind else { return false }
                    return kind == .nectarCells || kind == .ripeningGallery || kind == .honeyStores
                }
            case .sentry:
                startsOver = false
            case .heaver:
                // The side she works from is built up now. (Rocks that go: `rocksChanged`.)
                startsOver = bee.target.map { target in !rockSpots(for: bee.role).contains { $0.point == target } } ?? false
            }
            guard startsOver else { continue }
            if isStill { settle(bee) }
            begin(bee)
        }
        if let queen, let home = queen.target, home != doorPoint(.queensChamber) {
            queen.halt()
            queen.removeFromParent()
            self.queen = nil
        }
    }

    // MARK: Rounds

    /// Drops whatever the bee was doing and starts its job.
    func begin(_ bee: BeeNode) {
        let isAppearing = bee.alpha < 1
        if !isStill { bee.target = nil }
        bee.route = []
        bee.halt()
        bee.carry(nil)
        // Back to full size after the winter cluster.
        bee.setScale(HiveScene.scale(of: bee.role))
        if isAppearing { bee.run(SKAction.fadeIn(withDuration: 0.4)) }
        if isStill {
            bee.alpha = 1
            return
        }
        nextRound(bee)
    }

    /// Plans what the bee does next, from its job.
    private func nextRound(_ bee: BeeNode) {
        guard bee.parent != nil, !isStill else { return }
        switch bee.role {
        case .wander: wander(bee)
        case .builder(let id, let i): build(bee, id, i)
        case .sentry: patrol(bee)
        case .lookout: keepWatch(bee)
        case .nurse: nurse(bee)
        case .fanner: fan(bee)
        case .carrier: ferry(bee)
        case .sleeper: sleep(bee)
        case .cluster: huddle(bee)
        case .offDuty: idle(bee)
        case .heaver:
            // Every way to a rock is built up: she has time off.
            if let steps = strain(bee) { carryOut(steps, by: bee) } else { wander(bee) }
        }
    }

    private func carryOut(_ steps: [SKAction], by bee: BeeNode) {
        let again = SKAction.run { [weak self, weak bee] in
            guard let self, let bee else { return }
            self.nextRound(bee)
        }
        bee.run(SKAction.sequence(steps + [again]))
    }

    /// Flies slowly to some free cell nearby, around everything that stands in the way, and hovers
    /// there. Every few rounds she lands at a building and goes in for a while instead.
    private func wander(_ bee: BeeNode) {
        if Int.random(in: 0..<4) == 0, let (id, figure) = openHouse(for: bee) {
            let door = doorPoint(of: id, figure)
            bee.target = door
            carryOut(drift(bee, to: door, altitude: 0) + visit(bee, from: door, inside: threshold(of: id, figure)), by: bee)
            return
        }
        let here = HiveLayout.hex(at: bee.position)
        let near = map.strollCells.filter { (2...8).contains($0.distance(to: here)) }
        let goal = clearSpot(in: near.isEmpty ? map.strollCells : near, for: bee)
        bee.target = goal.point
        carryOut(drift(bee, to: goal.point, altitude: CGFloat.random(in: 34...60)) + [pause(0.6, 3)], by: bee)
    }

    /// Open comb around the Queen's Chamber, where the player looks first.
    private var idleCells: [Hex] {
        // Never at a rock or a ruin, or she would seem to be after it herself.
        let big = twigs.values.filter(\.isBig).flatMap(\.cells)
        // Nor right behind a chamber, which would hide her.
        let ahead = [Hex(0, 1), Hex(-1, 1), Hex(-1, 2)]
        let near = map.strollCells.filter { cell in
            (2...4).contains(cell.distance(to: Hex(0, 0))) && !big.contains { $0.distance(to: cell) <= 2 }
                && !ahead.contains { map.structure(on: cell + $0) != nil }
        }
        return near.isEmpty ? map.strollCells : near
    }

    /// A Builder without work: she stays around the middle, never goes in anywhere, and hovers
    /// looking this way and that for something to do.
    private func idle(_ bee: BeeNode) {
        let goal = clearSpot(in: idleCells, for: bee)
        bee.target = goal.point
        var steps = drift(bee, to: goal.point, altitude: CGFloat.random(in: 34...50))
        var side: CGFloat = Bool.random() ? 10 : -10
        for _ in 0..<Int.random(in: 2...4) {
            let toward = side
            steps.append(pause(0.9, 1.8))
            steps.append(SKAction.run { [weak bee] in bee?.turn(toward) })
            side = -side
        }
        steps.append(pause(0.8, 1.6))
        carryOut(steps, by: bee)
    }

    /// A building nearby with a door to go in by, and nobody at it.
    private func openHouse(for bee: BeeNode) -> (UUID, StructureFigure)? {
        let choices = (snapshot?.items ?? []).compactMap { item -> (UUID, StructureFigure)? in
            guard item.progress == nil, let figure = figures[item.id] else { return nil }
            switch item.kind {
            case .queensChamber, .broodNursery, .guardPost, .waxWorks: break
            // The vault.
            case .honeyStores where item.level >= 5: break
            default: return nil
            }
            guard let cell = map.door(of: item.id), cell.distance(to: HiveLayout.hex(at: bee.position)) <= 9 else { return nil }
            let door = HiveLayout.point(cell)
            let isTaken = (bees + [queen].compactMap { $0 }).contains { other in
                guard other !== bee else { return false }
                let there = other.target ?? other.position
                return hypot(there.x - door.x, there.y - door.y) < 40
            }
            return isTaken ? nil : (item.id, figure)
        }
        return choices.randomElement()
    }

    /// Flies to a spot on the site and hammers wax into place, sometimes after fetching more.
    private func build(_ bee: BeeNode, _ id: UUID, _ index: Int) {
        guard let place = workplace(id) else {
            // Done or gone; the roster will find it something else.
            carryOut([pause(0.5, 1)], by: bee)
            return
        }
        var steps: [SKAction] = []
        var here = bee.position
        if let figure = figures[id], figure.kind != .waxWorks, Int.random(in: 0..<5) == 0 {
            let store = jitter(someDoor(.waxWorks), 16)
            steps += flight(bee, from: here, to: store)
            steps.append(pause(0.4, 0.8))
            steps.append(load(bee, .wax))
            here = store
        }
        let spot = workSpot(on: id, index)
        let way: CGFloat = place.middle.x < spot.point.x ? -1 : 1
        steps += flight(bee, from: here, to: spot.point, altitude: spot.altitude)
        steps.append(load(bee, nil))
        steps.append(SKAction.run { [weak bee] in
            bee?.set(.flying)
            bee?.face(way * 10)
        })
        // Where the mallet comes down.
        let hit = CGPoint(x: spot.point.x + way * 41, y: spot.point.y + spot.altitude + 21)
        for _ in 0..<Int.random(in: 3...5) {
            steps.append(SKAction.run { [weak self, weak bee] in
                guard let self, let bee else { return }
                let depth = bee.zPosition + 0.05
                bee.strike { [weak self] in self?.puff(at: hit, depth: depth) }
            })
            steps.append(SKAction.wait(forDuration: BeeNode.strikeTime + Double.random(in: 0.05...0.25)))
        }
        carryOut(steps, by: bee)
    }

    /// Looks left and right from the Guard Post, and flies a circle around it now and then.
    private func keepWatch(_ bee: BeeNode) {
        let place = post(bee.role)
        bee.target = place.point
        var steps: [SKAction] = []
        if hypot(place.point.x - bee.position.x, place.point.y - bee.position.y) > 4 {
            steps += flight(bee, from: bee.position, to: place.point, altitude: place.altitude)
        } else if Int.random(in: 0..<4) == 0 {
            let start = CGPoint(x: place.point.x + 95, y: place.point.y)
            let rect = CGRect(x: place.point.x - 95, y: place.point.y - 58, width: 190, height: 116)
            steps += flight(bee, from: place.point, to: start, altitude: place.altitude + 12, speed: 60)
            steps.append(SKAction.run { [weak bee] in bee?.startDrift(cruise: place.altitude + 20, end: place.altitude + 12, duration: 7) })
            steps.append(SKAction.follow(CGPath(ellipseIn: rect, transform: nil), asOffset: false, orientToPath: false, duration: 7))
            steps += flight(bee, from: start, to: place.point, altitude: place.altitude, speed: 60)
        }
        steps.append(look(bee, .still))
        var side = place.faces
        for _ in 0..<Int.random(in: 2...4) {
            let toward = side * 10
            steps.append(SKAction.run { [weak bee] in bee?.face(toward) })
            steps.append(pause(1.2, 2.6))
            side = -side
        }
        carryOut(steps, by: bee)
    }

    /// Slowly up and down, low over the landing board.
    private func patrol(_ bee: BeeNode) {
        let home = post(bee.role).point
        let side: CGFloat = bee.position.x < gatePoint.x ? 1 : -1
        let spot = CGPoint(x: gatePoint.x + side * CGFloat.random(in: 34...62), y: home.y + CGFloat.random(in: -5...5))
        carryOut(drift(bee, to: spot, altitude: CGFloat.random(in: 24...36)) + [pause(1.2, 3.5)], by: bee)
    }

    /// In and out of the nursery, with a look around in between.
    private func nurse(_ bee: BeeNode) {
        let home = post(bee.role).point
        bee.target = home
        let spot = CGPoint(x: home.x + (home.x < threshold(.broodNursery).x ? -1 : 1) * CGFloat.random(in: 10...44), y: home.y - CGFloat.random(in: 6...26))
        var steps = drift(bee, to: home, altitude: 0)
        steps += visit(bee, from: home, inside: threshold(.broodNursery))
        steps += drift(bee, from: home, to: spot, altitude: CGFloat.random(in: 28...42))
        steps.append(pause(1, 3))
        carryOut(steps, by: bee)
    }

    private func fan(_ bee: BeeNode) {
        let place = post(bee.role)
        bee.target = place.point
        var steps: [SKAction] = []
        if hypot(place.point.x - bee.position.x, place.point.y - bee.position.y) > 4 {
            steps += flight(bee, from: bee.position, to: place.point, altitude: place.altitude)
        }
        steps.append(SKAction.run { [weak bee] in
            bee?.face(place.faces * 10)
            bee?.set(.fanning)
        })
        steps.append(pause(4, 7))
        steps.append(look(bee, .still))
        steps.append(pause(0.5, 1.2))
        carryOut(steps, by: bee)
    }

    /// Nectar from the cells to the gallery, and now and then ripe honey on to the stores.
    private func ferry(_ bee: BeeNode) {
        let cells = jitter(someDoor(.nectarCells), 18)
        let gallery = jitter(someDoor(.ripeningGallery), 18)
        var steps = drift(bee, to: cells, altitude: 16)
        steps += [pause(0.6, 1.2), load(bee, .nectar)]
        steps += drift(bee, from: cells, to: gallery, altitude: 16)
        steps += [load(bee, nil), pause(0.6, 1.4)]
        if Int.random(in: 0..<2) == 0 {
            let stores = jitter(someDoor(.honeyStores), 18)
            steps.append(load(bee, .honey))
            steps += drift(bee, from: gallery, to: stores, altitude: 16)
            steps += [load(bee, nil), pause(0.6, 1.4)]
        }
        carryOut(steps, by: bee)
    }

    private func sleep(_ bee: BeeNode) {
        let place = post(bee.role)
        bee.target = place.point
        let index: Int
        if case .sleeper(let i) = bee.role { index = i } else { index = 0 }
        var steps: [SKAction] = []
        if hypot(place.point.x - bee.position.x, place.point.y - bee.position.y) > 4 || bee.altitude > 1 {
            steps += flight(bee, from: bee.position, to: place.point)
        }
        steps.append(SKAction.run { [weak bee] in
            bee?.face(place.faces * 10)
            bee?.set(.asleep)
        })
        steps.append(pause(3, 7))
        // A few of them snore.
        if index % 5 == 0 {
            steps.append(SKAction.run { [weak self] in
                self?.snore(at: CGPoint(x: place.point.x + 12, y: place.point.y + 78))
            })
        }
        carryOut(steps, by: bee)
    }

    /// Takes its place in the winter cluster and shivers.
    private func huddle(_ bee: BeeNode) {
        let place = post(bee.role)
        bee.target = place.point
        var steps: [SKAction] = []
        if hypot(place.point.x - bee.position.x, place.point.y - bee.position.y) > 4 || abs(place.altitude - bee.altitude) > 1 {
            steps += flight(bee, from: bee.position, to: place.point, altitude: place.altitude)
        }
        steps.append(SKAction.run { [weak bee] in
            bee?.face(place.faces * 10)
            bee?.set(.shivering)
        })
        steps.append(pause(6, 12))
        carryOut(steps, by: bee)
    }

    // MARK: Steps

    func pause(_ shortest: Double, _ longest: Double) -> SKAction {
        SKAction.wait(forDuration: Double.random(in: shortest...longest))
    }

    func look(_ bee: BeeNode, _ motion: BeeNode.Motion) -> SKAction {
        SKAction.run { [weak bee] in bee?.set(motion) }
    }

    func load(_ bee: BeeNode, _ load: BeeLoad?) -> SKAction {
        SKAction.run { [weak bee] in bee?.carry(load) }
    }

    private func walk(_ bee: BeeNode, from a: CGPoint, to b: CGPoint) -> [SKAction] {
        let start = SKAction.run { [weak bee] in
            bee?.face(b.x - a.x)
            bee?.set(.walking)
        }
        let speed = HiveScene.walkSpeed * CGFloat.random(in: 0.85...1.2)
        return [start, SKAction.move(to: b, duration: Double(distance(a, b) / speed)), look(bee, .still)]
    }

    /// From the ground in front of a door into the building, and out again after a while.
    private func visit(_ bee: BeeNode, from door: CGPoint, inside: CGPoint) -> [SKAction] {
        [pause(0.3, 0.7)] + walk(bee, from: door, to: inside)
            + [SKAction.fadeOut(withDuration: 0.35), pause(2, 5), SKAction.fadeIn(withDuration: 0.35)]
            + walk(bee, from: inside, to: door) + [pause(0.3, 0.8)]
    }

    /// A slow flight in soft curves around everything that stands in the way. Where there is no way
    /// around, over it. `altitude` is where it ends: on the ground at 0, otherwise she stays in the air.
    /// `cell` is the last free one on the way, for an end that lies on something.
    func drift(_ bee: BeeNode, from start: CGPoint? = nil, to end: CGPoint, altitude: CGFloat, by cell: Hex? = nil) -> [SKAction] {
        let start = start ?? bee.position
        let from = HiveLayout.hex(at: start), to = cell ?? HiveLayout.hex(at: end)
        let cells = map.path(from: from, to: to)
        bee.route = cells ?? []
        // Each keeps a little to one side, so bees on the same path don't fly in one line.
        let side = CGFloat.random(in: -16...16), ahead = CGFloat.random(in: -8...8)
        let corners = (cells ?? []).dropFirst().dropLast().map { cell in
            let p = HiveLayout.point(cell)
            return CGPoint(x: p.x + side, y: p.y + ahead)
        }
        return drift(bee, through: [start] + corners + [end], cruise: cells == nil && distance(start, end) > HiveLayout.cellWidth * 1.5 ? 105 : max(altitude, CGFloat.random(in: 38...58)), altitude: altitude)
    }

    private func drift(_ bee: BeeNode, through points: [CGPoint], cruise: CGFloat, altitude: CGFloat) -> [SKAction] {
        let path = CGMutablePath()
        path.move(to: points[0])
        // Each corner pulls the curve towards it; the curve passes halfway between two corners.
        for i in points.indices.dropFirst().dropLast() {
            let next = points[i + 1]
            let isLast = i == points.count - 2
            path.addQuadCurve(to: isLast ? next : CGPoint(x: (points[i].x + next.x) / 2, y: (points[i].y + next.y) / 2), control: points[i])
        }
        if points.count == 2 { path.addLine(to: points[1]) }
        let length = zip(points, points.dropFirst()).reduce(0) { $0 + distance($1.0, $1.1) }
        let duration = max(1.4, Double(length / (HiveScene.driftSpeed * CGFloat.random(in: 0.85...1.2))) + 0.8)
        let start = SKAction.run { [weak bee] in bee?.startDrift(cruise: cruise, end: altitude, duration: duration) }
        let fly = SKAction.follow(path, asOffset: false, orientToPath: false, duration: duration)
        // Gathers speed, keeps it, and slows down again.
        let ramp = Float(min(0.4, 0.9 / duration)), top = 1 / (1 - ramp)
        fly.timingFunction = { t in
            if t < ramp { return top * t * t / (2 * ramp) }
            if t > 1 - ramp { return 1 - top * (1 - t) * (1 - t) / (2 * ramp) }
            return top * (t - ramp / 2)
        }
        return [start, fly] + (altitude > 0 ? [] : [look(bee, .still)])
    }

    func flight(_ bee: BeeNode, from a: CGPoint, to b: CGPoint, altitude: CGFloat = 0, cruise: CGFloat? = nil,
                speed: CGFloat = HiveScene.errandSpeed) -> [SKAction] {
        let length = distance(a, b)
        let duration = max(0.35, Double(length / (speed * CGFloat.random(in: 0.9...1.15))))
        let high = cruise ?? max(altitude, min(24 + length * 0.18, 95))
        let start = SKAction.run { [weak bee] in
            bee?.face(b.x - a.x)
            bee?.set(.flying)
            bee?.glide(cruise: high, end: altitude, duration: duration)
        }
        let move = SKAction.move(to: b, duration: duration)
        move.timingMode = .easeInEaseOut
        return [start, move] + (altitude > 0 ? [] : [look(bee, .still)])
    }

    /// On screen, ground that runs away from the viewer is shortened, so it takes longer to cross.
    private func distance(_ a: CGPoint, _ b: CGPoint) -> CGFloat {
        hypot(b.x - a.x, (b.y - a.y) / HiveLayout.tilt)
    }

    // MARK: Events

    /// Foraging teams came home, each with this much nectar.
    func flyHome(loads: [Double]) {
        pendingArrivals.append(contentsOf: loads)
    }

    func hatch(_ count: Int) {
        pendingHatchlings += count
    }

    private func showPendingEvents() {
        for id in pendingCelebrations { celebrate(id) }
        pendingCelebrations = []
        if pendingDepartures > 0, hasPlacedBees {
            if !isStill { for i in 0..<pendingDepartures { sendTeam(after: Double(i) * 1.2) } }
            pendingDepartures = 0
            needsRoster = true
        }
        if !pendingArrivals.isEmpty, hasPlacedBees {
            // After a long absence only the last few teams are shown one by one.
            let shown = pendingArrivals.suffix(4)
            let rest = pendingArrivals.dropLast(4).reduce(0, +)
            for (i, nectar) in shown.enumerated() {
                bringTeam(nectar: nectar + (i == 0 ? rest : 0), after: Double(i) * 1.4)
            }
            pendingArrivals = []
            needsRoster = true
        }
        if pendingHatchlings > 0, hasPlacedBees {
            if !isStill { for i in 0..<min(pendingHatchlings, 5) { hatchling(after: Double(i) * 0.6) } }
            pendingHatchlings = 0
            needsRoster = true
        }
    }

    /// A spot high over the meadow, down the trail from the gate, where foragers come and go.
    private func awaySpot() -> CGPoint {
        CGPoint(x: gatePoint.x + CGFloat.random(in: -200...200), y: gatePoint.y - 640)
    }

    /// Ends an errand: the bee gets a job again.
    func finishErrand(_ bee: BeeNode) -> SKAction {
        SKAction.run { [weak self, weak bee] in
            guard let self, let bee else { return }
            bee.isBusy = false
            bee.target = nil
            bee.role = .wander
            bee.setScale(HiveScene.scale(of: bee.role))
            bee.route = []
            bee.speed = self.pace
            self.nextRound(bee)
            self.needsRoster = true
        }
    }

    private func sendTeam(after delay: Double) {
        for i in 0..<HiveScene.beesPerTrip {
            let bee: BeeNode
            let idle = bees.filter { !$0.isBusy && ($0.role == .wander || isSleeper($0)) }
            if let one = idle.first(where: { $0.trade == .forager }) ?? idle.first {
                bee = one
            } else {
                bee = newBee(.wander)
                bee.position = doorPoint(.queensChamber)
            }
            bee.standBy()
            bee.trade = .forager
            bee.target = nil
            bee.isBusy = true
            bee.isLeaving = true
            let gate = jitter(CGPoint(x: gatePoint.x, y: gatePoint.y - 30), 26)
            var steps = [SKAction.wait(forDuration: delay + Double(i) * 0.35)]
            steps += flight(bee, from: bee.position, to: gate, altitude: 20)
            steps.append(pause(0.3, 0.7))
            steps += flight(bee, from: gate, to: awaySpot(), altitude: 120, cruise: 130, speed: HiveScene.fastSpeed)
            steps.append(SKAction.fadeOut(withDuration: 0.4))
            steps.append(SKAction.run { [weak self, weak bee] in
                guard let self, let bee else { return }
                self.bees.removeAll { $0 === bee }
            })
            steps.append(SKAction.removeFromParent())
            bee.run(SKAction.sequence(steps))
        }
    }

    private func isBuilder(_ bee: BeeNode, of id: UUID) -> Bool {
        if case .builder(let site, _) = bee.role { return site == id }
        return false
    }

    private func isSleeper(_ bee: BeeNode) -> Bool {
        if case .sleeper = bee.role { return true }
        return false
    }

    /// A team comes home and unloads at the Nectar Cells.
    private func bringTeam(nectar: Double, after delay: Double) {
        let amount = "+\(Int(nectar))"
        let store = snapshot?.built(.nectarCells).randomElement()?.id
        if isStill {
            floatAmount(amount, over: store)
            return
        }
        for i in 0..<HiveScene.beesPerTrip {
            let bee = newBee(.wander)
            bee.trade = .forager
            bee.isBusy = true
            bee.position = awaySpot()
            bee.altitude = 120
            bee.alpha = 0
            bee.carry(.nectar)
            let gate = jitter(CGPoint(x: gatePoint.x, y: gatePoint.y - 30), 26)
            let door = store.flatMap { id in figures[id].map { doorPoint(of: id, $0) } } ?? doorPoint(.nectarCells)
            let cells = jitter(door, 24)
            var steps = [SKAction.wait(forDuration: delay + Double(i) * 0.4), SKAction.fadeIn(withDuration: 0.4)]
            steps += flight(bee, from: bee.position, to: gate, altitude: 20, cruise: 120, speed: HiveScene.fastSpeed)
            steps.append(pause(0.2, 0.6))
            steps += flight(bee, from: gate, to: cells, altitude: 16)
            steps.append(load(bee, nil))
            if i == 0 { steps.append(SKAction.run { [weak self] in self?.floatAmount(amount, over: store) }) }
            steps.append(pause(0.5, 1))
            steps.append(finishErrand(bee))
            bee.run(SKAction.sequence(steps))
        }
    }

    /// A new bee climbs out of the nursery and looks around.
    private func hatchling(after delay: Double) {
        let bee = newBee(.wander)
        // A worker's first job.
        bee.trade = .nurse
        let full = BeeNode.usualScale
        let door = doorPoint(.broodNursery)
        bee.isBusy = true
        bee.position = door
        bee.setScale(full * 0.3)
        bee.alpha = 0
        let pop = SKAction.group([SKAction.fadeIn(withDuration: 0.2), SKAction.scale(to: full * 1.15, duration: 0.3)])
        let burst = SKAction.run { [weak self] in self?.sparkle(at: CGPoint(x: door.x, y: door.y + 20), reach: 38, count: 6) }
        var steps = [SKAction.wait(forDuration: delay), burst, pop, SKAction.scale(to: full, duration: 0.15), pause(0.5, 1)]
        steps += walk(bee, from: door, to: jitter(CGPoint(x: door.x + 24, y: door.y - 8), 12))
        steps.append(finishErrand(bee))
        bee.run(SKAction.sequence(steps))
    }

    /// Work is done: the building pops, sparkles fly and its builders circle it once.
    private func celebrate(_ id: UUID) {
        guard let figure = figures[id], !isStill else { return }
        let node = figure.node
        node.bounce(big: true)
        let middle = CGPoint(x: node.position.x, y: node.position.y + node.topHeight * 0.5)
        let half = HiveLayout.halfWidth(figure.kind) + 20
        sparkle(at: middle, reach: half * 1.25, count: 16)

        let rect = CGRect(x: node.position.x - half, y: node.position.y - half * 0.6, width: half * 2, height: half * 1.2)
        let ring = CGPath(ellipseIn: rect, transform: nil)
        let start = CGPoint(x: rect.maxX, y: rect.midY)
        for (i, bee) in bees.filter({ !$0.isBusy && isBuilder($0, of: id) }).enumerated() {
            bee.standBy()
            bee.carry(nil)
            bee.isBusy = true
            var steps = [SKAction.wait(forDuration: Double(i) * 0.35)]
            steps += flight(bee, from: bee.position, to: start, altitude: 70)
            steps.append(SKAction.run { [weak bee] in bee?.startDrift(cruise: 80, end: 60, duration: 2.2) })
            steps.append(SKAction.follow(ring, asOffset: false, orientToPath: false, duration: 2.2))
            steps.append(finishErrand(bee))
            bee.run(SKAction.sequence(steps))
        }
        needsRoster = true
    }

    // MARK: The queen and the waiting foragers

    /// From level 2 the queen comes out of her chamber now and then, by day. Not in winter.
    func showQueen() {
        let isOut = (snapshot?.level(.queensChamber) ?? 0) >= 2 && snapshot?.isAsleep == false && snapshot?.isWintering == false
        guard isOut else {
            queen?.removeFromParent()
            queen = nil
            return
        }
        let door = doorPoint(.queensChamber)
        if queen == nil {
            let bee = BeeNode(isQueen: true)
            bee.position = door
            bee.target = door
            stage.addChild(bee)
            queen = bee
            if !isStill { stroll(bee) }
        } else if isStill, let queen {
            queen.halt()
            queen.position = door
            queen.target = door
            queen.alpha = 1
            queen.altitude = 0
        } else if let queen, !queen.hasActions() {
            stroll(queen)
        }
    }

    private func stroll(_ bee: BeeNode) {
        let home = doorPoint(.queensChamber), door = threshold(.queensChamber)
        bee.target = home
        bee.position = door
        bee.alpha = 0
        let spot = CGPoint(x: home.x + CGFloat.random(in: -16...16), y: home.y)
        var steps = [SKAction.fadeIn(withDuration: 0.5)]
        steps += walk(bee, from: door, to: spot)
        steps.append(pause(1, 2))
        // One slow round in front of her chamber, for everybody to see.
        let side: CGFloat = Bool.random() ? 1 : -1
        let round = [CGPoint(x: 105, y: -12), CGPoint(x: 90, y: -74), CGPoint(x: -90, y: -74), CGPoint(x: -105, y: -12)]
        steps += drift(bee, through: [spot] + round.map { CGPoint(x: spot.x + $0.x * side, y: spot.y + $0.y) } + [spot], cruise: 46, altitude: 0)
        steps.append(pause(0.6, 1.2))
        steps += walk(bee, from: spot, to: door)
        steps += [SKAction.fadeOut(withDuration: 0.5), pause(7, 15)]
        steps.append(SKAction.run { [weak self, weak bee] in
            guard let self, let bee else { return }
            self.stroll(bee)
        })
        bee.run(SKAction.sequence(steps))
    }

    /// A few loaded foragers sit at the gate while the nectar cells are full.
    func showWaitingForagers(_ waiting: Bool) {
        waitingForagers?.removeFromParent()
        waitingForagers = nil
        guard waiting else { return }
        let group = SKNode()
        let y = gatePoint.y - 74
        group.position = CGPoint(x: gatePoint.x, y: y)
        group.zPosition = HiveLayout.depth(y)
        for i in -1...1 {
            let bee = BeeNode()
            bee.position = CGPoint(x: CGFloat(i) * 44, y: i == 0 ? -8 : 0)
            bee.zPosition = i == 0 ? 0.1 : 0
            bee.carry(.nectar)
            bee.face(i > 0 ? -10 : 10)
            group.addChild(bee)
        }
        stage.addChild(group)
        waitingForagers = group
    }

    // MARK: Effects

    /// A few flakes of wax fall from where a builder is working.
    private func puff(at p: CGPoint, depth: CGFloat) {
        for _ in 0..<2 {
            let flake = SKSpriteNode(texture: HiveTextures.drop(.wax), size: CGSize(width: 8, height: 9))
            flake.position = p
            flake.zPosition = depth
            let dx = CGFloat.random(in: -20...20)
            let up = SKAction.moveBy(x: dx * 0.5, y: 9, duration: 0.18)
            up.timingMode = .easeOut
            let fall = SKAction.moveBy(x: dx * 0.5, y: -26, duration: 0.42)
            fall.timingMode = .easeIn
            flake.run(SKAction.sequence([
                up, SKAction.group([fall, SKAction.fadeOut(withDuration: 0.42)]), SKAction.removeFromParent(),
            ]))
            stage.addChild(flake)
        }
        // At night the builders work by a small warm light.
        guard snapshot?.isAsleep == true else { return }
        let lantern = SKSpriteNode(texture: HiveTextures.glow, size: CGSize(width: 90, height: 90))
        lantern.position = p
        lantern.color = UIColor(red: 1, green: 0.80, blue: 0.40, alpha: 1)
        lantern.colorBlendFactor = 1
        lantern.blendMode = .add
        lantern.alpha = 0
        lantern.run(SKAction.sequence([
            SKAction.fadeAlpha(to: 0.5, duration: 0.15), SKAction.wait(forDuration: 0.2),
            SKAction.fadeOut(withDuration: 0.35), SKAction.removeFromParent(),
        ]))
        glows.addChild(lantern)
    }

    func sparkle(at p: CGPoint, reach: CGFloat, count: Int) {
        for i in 0..<count {
            let star = SKSpriteNode(texture: HiveTextures.sparkle, size: CGSize(width: 22, height: 22))
            star.position = p
            star.setScale(0.3)
            let angle = CGFloat(i) / CGFloat(count) * 2 * .pi
            let far = reach * CGFloat.random(in: 0.6...1)
            let out = SKAction.moveBy(x: cos(angle) * far, y: sin(angle) * far * 0.8, duration: 0.7)
            out.timingMode = .easeOut
            star.run(SKAction.sequence([
                SKAction.group([out, SKAction.scale(to: 1.2, duration: 0.3), SKAction.rotate(byAngle: 1.5, duration: 0.7)]),
                SKAction.fadeOut(withDuration: 0.3), SKAction.removeFromParent(),
            ]))
            glows.addChild(star)
        }
    }

    private func floatAmount(_ text: String, over id: UUID?) {
        guard let figure = id.flatMap({ figures[$0] }) ?? anyFigure(.nectarCells) else { return }
        let label = SKLabelNode(fontNamed: "AvenirNext-Heavy")
        label.text = text
        label.fontSize = 22
        label.fontColor = HiveInk.nectar.lighter(0.3).ui
        label.setScale(tagScale)
        label.position = CGPoint(x: figure.middle.x, y: figure.middle.y + figure.node.topHeight + 10)
        label.zPosition = 10
        let drop = SKSpriteNode(texture: HiveTextures.drop(.nectar), size: CGSize(width: 16, height: 18))
        drop.position = CGPoint(x: -label.frame.width / tagScale / 2 - 12, y: 8)
        label.addChild(drop)
        let back = SKShapeNode(rectOf: CGSize(width: label.frame.width / tagScale + 46, height: 30), cornerRadius: 15)
        back.fillColor = HiveInk.ink.alpha(0.78).ui
        back.strokeColor = .clear
        back.position = CGPoint(x: -9, y: 8)
        back.zPosition = -1
        label.addChild(back)
        let rise = isStill ? SKAction.wait(forDuration: 1.6) : SKAction.moveBy(x: 0, y: 60, duration: 1.6)
        rise.timingMode = .easeOut
        label.run(SKAction.sequence([rise, SKAction.fadeOut(withDuration: 0.5), SKAction.removeFromParent()]))
        tags.addChild(label)
    }

    private func snore(at p: CGPoint) {
        let label = SKLabelNode(fontNamed: "AvenirNext-DemiBold")
        label.text = "z"
        label.fontSize = 20
        label.fontColor = UIColor(white: 1, alpha: 0.9)
        label.position = p
        label.alpha = 0
        label.run(SKAction.sequence([
            SKAction.group([
                SKAction.moveBy(x: 16, y: 46, duration: 2.4), SKAction.scale(to: 1.5, duration: 2.4),
                SKAction.sequence([SKAction.fadeIn(withDuration: 0.5), SKAction.wait(forDuration: 1), SKAction.fadeOut(withDuration: 0.9)]),
            ]),
            SKAction.removeFromParent(),
        ]))
        glows.addChild(label)
    }
}
