import SpriteKit
import UIKit

/// The bees and their jobs. Each bee plans one short round of actions at a time and
/// then asks for the next one, so a change in the hive shows within seconds and
/// almost nothing has to be worked out per frame.
extension HiveScene {
    private static let mostBees = 34
    private static let walkSpeed: CGFloat = 38
    private static let flySpeed: CGFloat = 165
    private static let beesPerTrip = 3

    /// Called every frame while the hive shows.
    func updateBees() {
        guard snapshot != nil else { return }
        showPendingEvents()
        if needsRoster {
            needsRoster = false
            fillRoster()
        }
        for bee in bees { bee.zPosition = HiveLayout.depth(bee.position.y) }
        if let queen { queen.zPosition = HiveLayout.depth(queen.position.y) }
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

        let sites = StructureKind.allCases.filter { hive.cells[$0]?.progress != nil }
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
            if let bee = free.popLast() {
                bee.role = role
                if snapshot.reduceMotion { settle(bee) }
                begin(bee)
            } else {
                let bee = newBee(role)
                if !hasPlacedBees || snapshot.reduceMotion {
                    settle(bee)
                } else {
                    // A bee that comes later steps out of the Queen's Chamber.
                    bee.position = HiveLayout.door(.queensChamber)
                    bee.alpha = 0
                    bee.run(SKAction.fadeIn(withDuration: 0.4))
                }
                begin(bee)
            }
        }
        for bee in free { dismiss(bee) }
        hasPlacedBees = true
    }

    private func newBee(_ role: BeeNode.Role) -> BeeNode {
        let bee = BeeNode()
        bee.role = role
        bee.speed = pace
        bees.append(bee)
        stage.addChild(bee)
        return bee
    }

    private func dismiss(_ bee: BeeNode) {
        bees.removeAll { $0 === bee }
        bee.halt()
        bee.run(SKAction.sequence([SKAction.fadeOut(withDuration: 0.4), SKAction.removeFromParent()]))
    }

    private var pace: CGFloat { CGFloat(min(max(snapshot?.pace ?? 1, 0.8), 1.7)) }
    private var isStill: Bool { snapshot?.reduceMotion == true }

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

    // MARK: Where each job is done

    /// The spot and height of a bee at its job, and which way it looks.
    private func post(_ role: BeeNode.Role) -> (point: CGPoint, altitude: CGFloat, faces: CGFloat) {
        switch role {
        case .wander:
            let spot = clearSpot(near: HiveLayout.crossings.shuffled(), for: nil)
            return (spot.point, 0, Bool.random() ? 1 : -1)
        case .builder(let kind, let i):
            let spot = workSpot(on: kind, i)
            return (spot.point, spot.altitude, HiveLayout.point(kind).x - spot.point.x)
        case .sentry(let i):
            let gate = HiveLayout.entrance
            return (CGPoint(x: gate.x + (i == 0 ? -46 : 46), y: gate.y - 34 - CGFloat(i) * 12), 0, i == 0 ? 1 : -1)
        case .nurse(let i):
            let door = HiveLayout.door(.broodNursery)
            return (CGPoint(x: door.x + (i == 0 ? 52 : -52), y: door.y - 6), 0, i == 0 ? -1 : 1)
        case .fanner(let i):
            let gallery = HiveLayout.point(.ripeningGallery)
            return (CGPoint(x: gallery.x + (i == 0 ? -26 : 26), y: gallery.y - 38), 21, i == 0 ? 1 : -1)
        case .carrier:
            return (jitter(HiveLayout.door(.nectarCells), 24), 0, 1)
        case .sleeper(let i):
            let spots = HiveLayout.sleepingSpots
            return (spots[i % spots.count], 0, i % 2 == 0 ? 1 : -1)
        }
    }

    /// Puts a bee where its job is, without the trip there.
    private func settle(_ bee: BeeNode) {
        bee.halt()
        let place = post(bee.role)
        bee.position = place.point
        bee.altitude = place.altitude
        bee.face(place.faces * 10)
        bee.crossing = HiveLayout.nearestCrossing(to: place.point)
        bee.alpha = 1
        bee.setScale(BeeNode.usualScale)
        bee.carry(nil)
    }

    private func workSpot(on kind: StructureKind, _ index: Int) -> (point: CGPoint, altitude: CGFloat) {
        let base = HiveLayout.point(kind)
        // Each builder has its own part of the site: the middle, the left or the right.
        let part: CGFloat = [0, -68, 68][index % 3]
        let x = part + CGFloat.random(in: -14...14)
        // Along the front edge of the base, so the bee is never behind the building.
        let y = -58 + max(0, abs(x) - 55) * 1.0
        let top = max(structures[kind]?.topHeight ?? 60, 50)
        return (CGPoint(x: base.x + x, y: base.y + y), CGFloat.random(in: 12...max(20, top * 0.75 + 20)))
    }

    private func jitter(_ p: CGPoint, _ reach: CGFloat) -> CGPoint {
        CGPoint(x: p.x + CGFloat.random(in: -reach...reach), y: p.y + CGFloat.random(in: -reach...reach) * 0.6)
    }

    /// A spot near one of `places` that no other bee stands on or is walking to, or else the freest one.
    private func clearSpot(near places: [CGPoint], for bee: BeeNode?) -> (point: CGPoint, place: Int) {
        let others = bees.filter { $0 !== bee }.map { $0.target ?? $0.position }
        var best = (point: CGPoint.zero, place: 0)
        var bestRoom: CGFloat = -1
        for i in 0..<max(places.count * 2, 10) {
            let place = i % max(places.count, 1)
            let spot = jitter(places.isEmpty ? .zero : places[place], 44)
            // In bee sizes, as seen on screen.
            let room = others.map { hypot(($0.x - spot.x) / 58, ($0.y - spot.y) / 46) }.min() ?? 9
            if room > bestRoom { (best, bestRoom) = ((spot, place), room) }
            if room >= 1.2 { break }
        }
        return best
    }

    // MARK: Rounds

    /// Drops whatever the bee was doing and starts its job.
    private func begin(_ bee: BeeNode) {
        let isAppearing = bee.alpha < 1
        bee.target = nil
        bee.halt()
        bee.carry(nil)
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
        case .builder(let kind, let i): build(bee, kind, i)
        case .sentry: patrol(bee)
        case .nurse: nurse(bee)
        case .fanner: fan(bee)
        case .carrier: ferry(bee)
        case .sleeper: sleep(bee)
        }
    }

    private func carryOut(_ steps: [SKAction], by bee: BeeNode) {
        let again = SKAction.run { [weak self, weak bee] in
            guard let self, let bee else { return }
            self.nextRound(bee)
        }
        bee.run(SKAction.sequence(steps + [again]))
    }

    private func wander(_ bee: BeeNode) {
        let here = HiveLayout.crossings[bee.crossing]
        if bee.altitude > 1 || hypot(here.x - bee.position.x, here.y - bee.position.y) > 60 {
            // Back from another job: fly to the nearest path first.
            bee.crossing = HiveLayout.nearestCrossing(to: bee.position)
            let spot = clearSpot(near: [HiveLayout.crossings[bee.crossing]], for: bee).point
            bee.target = spot
            carryOut(flight(bee, from: bee.position, to: spot) + [pause(0.3, 1.2)], by: bee)
            return
        }
        let ways = HiveLayout.lanes[bee.crossing].shuffled()
        let next = clearSpot(near: ways.map { HiveLayout.crossings[$0] }, for: bee)
        bee.crossing = ways[next.place]
        bee.target = next.point
        carryOut(walk(bee, from: bee.position, to: next.point) + [pause(0.4, 2.8)], by: bee)
    }

    /// Flies to a spot on the site and pats wax into place, sometimes after fetching more.
    private func build(_ bee: BeeNode, _ kind: StructureKind, _ index: Int) {
        var steps: [SKAction] = []
        var here = bee.position
        if kind != .waxWorks, Int.random(in: 0..<5) == 0 {
            let store = jitter(HiveLayout.door(.waxWorks), 20)
            steps += flight(bee, from: here, to: store)
            steps.append(pause(0.4, 0.8))
            steps.append(load(bee, .wax))
            here = store
        }
        let spot = workSpot(on: kind, index)
        let middle = HiveLayout.point(kind).x
        steps += flight(bee, from: here, to: spot.point, altitude: spot.altitude)
        steps.append(load(bee, nil))
        steps.append(SKAction.run { [weak bee] in
            bee?.set(.flying)
            bee?.face(middle - spot.point.x)
        })
        for _ in 0..<Int.random(in: 4...7) {
            steps.append(SKAction.run { [weak self, weak bee] in
                guard let self, let bee else { return }
                bee.pat()
                self.puff(at: CGPoint(x: spot.point.x, y: spot.point.y + spot.altitude + 14), depth: bee.zPosition + 0.05)
            })
            steps.append(pause(0.3, 0.45))
        }
        carryOut(steps, by: bee)
    }

    /// Up and down the landing board.
    private func patrol(_ bee: BeeNode) {
        let home = post(bee.role).point
        let steps: [SKAction]
        if hypot(home.x - bee.position.x, home.y - bee.position.y) > 150 || bee.altitude > 1 {
            steps = flight(bee, from: bee.position, to: home)
        } else {
            let side: CGFloat = bee.position.x < HiveLayout.entrance.x ? 1 : -1
            steps = walk(bee, from: bee.position, to: CGPoint(x: HiveLayout.entrance.x + side * CGFloat.random(in: 30...56), y: home.y))
        }
        carryOut(steps + [pause(1.2, 3.5)], by: bee)
    }

    /// In and out of the nursery.
    private func nurse(_ bee: BeeNode) {
        let home = post(bee.role).point
        let door = CGPoint(x: HiveLayout.door(.broodNursery).x, y: HiveLayout.door(.broodNursery).y + 6)
        var steps: [SKAction] = []
        if hypot(home.x - bee.position.x, home.y - bee.position.y) > 60 || bee.altitude > 1 {
            steps += flight(bee, from: bee.position, to: home)
        }
        steps += walk(bee, from: home, to: door)
        steps += [SKAction.fadeOut(withDuration: 0.35), pause(1.5, 4), SKAction.fadeIn(withDuration: 0.35)]
        steps += walk(bee, from: door, to: home)
        steps.append(pause(1, 3))
        carryOut(steps, by: bee)
    }

    private func fan(_ bee: BeeNode) {
        let place = post(bee.role)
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
        let cells = jitter(HiveLayout.door(.nectarCells), 22)
        let gallery = jitter(HiveLayout.door(.ripeningGallery), 22)
        var steps = flight(bee, from: bee.position, to: cells)
        steps += [pause(0.6, 1.2), load(bee, .nectar)]
        steps += flight(bee, from: cells, to: gallery)
        steps += [load(bee, nil), pause(0.6, 1.4)]
        if Int.random(in: 0..<2) == 0 {
            let stores = jitter(HiveLayout.door(.honeyStores), 22)
            steps.append(load(bee, .honey))
            steps += flight(bee, from: gallery, to: stores)
            steps += [load(bee, nil), pause(0.6, 1.4)]
        }
        carryOut(steps, by: bee)
    }

    private func sleep(_ bee: BeeNode) {
        let place = post(bee.role)
        let index: Int
        if case .sleeper(let i) = bee.role { index = i } else { index = 0 }
        var steps: [SKAction] = []
        if hypot(place.point.x - bee.position.x, place.point.y - bee.position.y) > 4 {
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
                self?.snore(at: CGPoint(x: place.point.x + 12, y: place.point.y + 34))
            })
        }
        carryOut(steps, by: bee)
    }

    // MARK: Steps

    private func pause(_ shortest: Double, _ longest: Double) -> SKAction {
        SKAction.wait(forDuration: Double.random(in: shortest...longest))
    }

    private func look(_ bee: BeeNode, _ motion: BeeNode.Motion) -> SKAction {
        SKAction.run { [weak bee] in bee?.set(motion) }
    }

    private func load(_ bee: BeeNode, _ load: BeeLoad?) -> SKAction {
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

    private func flight(_ bee: BeeNode, from a: CGPoint, to b: CGPoint, altitude: CGFloat = 0, cruise: CGFloat? = nil) -> [SKAction] {
        let length = distance(a, b)
        let duration = max(0.35, Double(length / (HiveScene.flySpeed * CGFloat.random(in: 0.9...1.15))))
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
        for kind in pendingCelebrations { celebrate(kind) }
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

    /// A spot past the edge of the world, down the trail from the gate.
    private func awaySpot() -> CGPoint {
        CGPoint(x: CGFloat.random(in: -160...160), y: HiveLayout.worldRect.minY - 90)
    }

    /// Ends an errand: the bee gets a job again.
    private func finishErrand(_ bee: BeeNode) -> SKAction {
        SKAction.run { [weak self, weak bee] in
            guard let self, let bee else { return }
            bee.isBusy = false
            bee.target = nil
            bee.role = .wander
            bee.crossing = HiveLayout.nearestCrossing(to: bee.position)
            self.nextRound(bee)
            self.needsRoster = true
        }
    }

    private func sendTeam(after delay: Double) {
        for i in 0..<HiveScene.beesPerTrip {
            let bee: BeeNode
            if let idle = bees.first(where: { !$0.isBusy && ($0.role == .wander || isSleeper($0)) }) {
                bee = idle
            } else {
                bee = newBee(.wander)
                bee.position = HiveLayout.door(.queensChamber)
            }
            bee.halt()
            bee.target = nil
            bee.isBusy = true
            bee.isLeaving = true
            let gate = jitter(CGPoint(x: HiveLayout.entrance.x, y: HiveLayout.entrance.y - 30), 26)
            var steps = [SKAction.wait(forDuration: delay + Double(i) * 0.35)]
            steps += flight(bee, from: bee.position, to: gate)
            steps.append(pause(0.3, 0.7))
            steps += flight(bee, from: gate, to: awaySpot(), altitude: 120, cruise: 130)
            steps.append(SKAction.run { [weak self, weak bee] in
                guard let self, let bee else { return }
                self.bees.removeAll { $0 === bee }
            })
            steps.append(SKAction.removeFromParent())
            bee.run(SKAction.sequence(steps))
        }
    }

    private func isBuilder(_ bee: BeeNode, of kind: StructureKind) -> Bool {
        if case .builder(kind, _) = bee.role { return true }
        return false
    }

    private func isSleeper(_ bee: BeeNode) -> Bool {
        if case .sleeper = bee.role { return true }
        return false
    }

    private func bringTeam(nectar: Double, after delay: Double) {
        let amount = "+\(Int(nectar))"
        if isStill {
            floatAmount(amount)
            return
        }
        for i in 0..<HiveScene.beesPerTrip {
            let bee = newBee(.wander)
            bee.isBusy = true
            bee.position = awaySpot()
            bee.altitude = 120
            bee.carry(.nectar)
            let gate = jitter(CGPoint(x: HiveLayout.entrance.x, y: HiveLayout.entrance.y - 30), 26)
            let cells = jitter(HiveLayout.door(.nectarCells), 30)
            var steps = [SKAction.wait(forDuration: delay + Double(i) * 0.4)]
            steps += flight(bee, from: bee.position, to: gate, cruise: 120)
            steps.append(pause(0.2, 0.6))
            steps += flight(bee, from: gate, to: cells)
            steps.append(load(bee, nil))
            if i == 0 { steps.append(SKAction.run { [weak self] in self?.floatAmount(amount) }) }
            steps.append(pause(0.5, 1))
            steps.append(finishErrand(bee))
            bee.run(SKAction.sequence(steps))
        }
    }

    /// A new bee climbs out of the nursery and looks around.
    private func hatchling(after delay: Double) {
        let bee = newBee(.wander)
        let full = BeeNode.usualScale
        let door = HiveLayout.door(.broodNursery)
        bee.isBusy = true
        bee.position = door
        bee.setScale(full * 0.3)
        bee.alpha = 0
        let pop = SKAction.group([SKAction.fadeIn(withDuration: 0.2), SKAction.scale(to: full * 1.15, duration: 0.3)])
        let burst = SKAction.run { [weak self] in self?.sparkle(at: CGPoint(x: door.x, y: door.y + 20), reach: 38, count: 6) }
        var steps = [SKAction.wait(forDuration: delay), burst, pop, SKAction.scale(to: full, duration: 0.15), pause(0.5, 1)]
        steps += walk(bee, from: door, to: jitter(CGPoint(x: door.x + 60, y: door.y - 20), 20))
        steps.append(finishErrand(bee))
        bee.run(SKAction.sequence(steps))
    }

    /// Work is done: the building pops, sparkles fly and its builders circle it once.
    private func celebrate(_ kind: StructureKind) {
        guard let node = structures[kind], !isStill else { return }
        node.bounce(big: true)
        let middle = CGPoint(x: node.position.x, y: node.position.y + node.topHeight * 0.5)
        sparkle(at: middle, reach: 150, count: 16)

        let rect = CGRect(x: node.position.x - 125, y: node.position.y - 72, width: 250, height: 144)
        let ring = CGPath(ellipseIn: rect, transform: nil)
        let start = CGPoint(x: rect.maxX, y: rect.midY)
        for (i, bee) in bees.filter({ !$0.isBusy && isBuilder($0, of: kind) }).enumerated() {
            bee.halt()
            bee.carry(nil)
            bee.isBusy = true
            var steps = [SKAction.wait(forDuration: Double(i) * 0.35)]
            steps += flight(bee, from: bee.position, to: start, altitude: 70)
            steps.append(SKAction.follow(ring, asOffset: false, orientToPath: false, duration: 2.2))
            steps.append(finishErrand(bee))
            bee.run(SKAction.sequence(steps))
        }
        needsRoster = true
    }

    // MARK: The queen and the waiting foragers

    /// From level 2 the queen steps out of her chamber now and then, by day.
    func showQueen() {
        let isOut = (snapshot?.level(.queensChamber) ?? 0) >= 2 && snapshot?.isAsleep == false
        guard isOut else {
            queen?.removeFromParent()
            queen = nil
            return
        }
        let door = HiveLayout.door(.queensChamber)
        if queen == nil {
            let bee = BeeNode(isQueen: true)
            bee.position = door
            stage.addChild(bee)
            queen = bee
            if !isStill { stroll(bee) }
        } else if isStill, let queen {
            queen.halt()
            queen.position = door
            queen.alpha = 1
        } else if let queen, !queen.hasActions() {
            stroll(queen)
        }
    }

    private func stroll(_ bee: BeeNode) {
        let door = HiveLayout.door(.queensChamber)
        let spot = CGPoint(x: door.x + (Bool.random() ? 1 : -1) * CGFloat.random(in: 60...90), y: door.y - 12)
        var steps = [SKAction.fadeIn(withDuration: 0.5)]
        steps += walk(bee, from: door, to: spot)
        steps.append(pause(3, 6))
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
        let y = HiveLayout.entrance.y - 74
        group.position = CGPoint(x: HiveLayout.entrance.x, y: y)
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

    private func sparkle(at p: CGPoint, reach: CGFloat, count: Int) {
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

    private func floatAmount(_ text: String) {
        let cells = HiveLayout.point(.nectarCells)
        let label = SKLabelNode(fontNamed: "AvenirNext-Heavy")
        label.text = text
        label.fontSize = 22
        label.fontColor = HiveInk.nectar.lighter(0.3).ui
        label.setScale(tagScale)
        label.position = CGPoint(x: cells.x, y: cells.y + (structures[.nectarCells]?.topHeight ?? 60) + 10)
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
