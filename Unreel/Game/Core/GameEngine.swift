import Foundation

/// The rules of the game, as functions that change a `GameState`.
///
/// Nothing here runs on a timer. Every change is worked out from timestamps:
/// `advance(to:)` moves the hive from `clock` to the given moment, so builds,
/// ripening and hatching carry on while the app is closed.
extension GameState {

    // MARK: Days

    /// The game day a moment belongs to, as "2026-12-23". Days start at 4 am.
    static func day(of date: Date, calendar: Calendar = .current) -> String {
        let shifted = date.addingTimeInterval(-Double(Balance.dayStartHour) * 3600)
        let c = calendar.dateComponents([.year, .month, .day], from: shifted)
        return String(format: "%04d-%02d-%02d", c.year ?? 0, c.month ?? 0, c.day ?? 0)
    }

    /// The moment the game day of `date` ends (the next 4 am).
    static func dayEnd(of date: Date, calendar: Calendar = .current) -> Date {
        let shifted = date.addingTimeInterval(-Double(Balance.dayStartHour) * 3600)
        let start = calendar.startOfDay(for: shifted)
        let next = calendar.date(byAdding: .day, value: 1, to: start) ?? start.addingTimeInterval(86400)
        return next.addingTimeInterval(Double(Balance.dayStartHour) * 3600)
    }

    /// Whole game days from one day string to another (negative if `b` is earlier).
    static func days(from a: String, to b: String, calendar: Calendar = .current) -> Int {
        func parse(_ s: String) -> Date? {
            let p = s.split(separator: "-").compactMap { Int($0) }
            guard p.count == 3 else { return nil }
            return calendar.date(from: DateComponents(year: p[0], month: p[1], day: p[2], hour: 12))
        }
        guard let da = parse(a), let db = parse(b) else { return 0 }
        return calendar.dateComponents([.day], from: da, to: db).day ?? 0
    }

    /// The next time the clock shows `minutes` after midnight, strictly after `date`.
    static func next(minutes: Int, after date: Date, calendar: Calendar = .current) -> Date {
        let comps = DateComponents(hour: minutes / 60, minute: minutes % 60, second: 0)
        return calendar.nextDate(after: date, matching: comps, matchingPolicy: .nextTime)
            ?? date.addingTimeInterval(86400)
    }

    /// The target bedtime that belongs to the game day of `date`.
    func bedtime(forDayOf date: Date, calendar: Calendar = .current) -> Date {
        let end = GameState.dayEnd(of: date, calendar: calendar)
        let start = end.addingTimeInterval(-86400)
        // The bedtime falling inside this game day (4 am to 4 am).
        let t = GameState.next(minutes: targets.bedtimeMinutes, after: start.addingTimeInterval(-1), calendar: calendar)
        return t < end ? t : t.addingTimeInterval(-86400)
    }

    // MARK: Speeds

    func vigorMultiplier(at date: Date, calendar: Calendar = .current) -> Double {
        guard let vigor, vigor.day == GameState.day(of: date, calendar: calendar) else { return 1 }
        return vigor.level.multiplier
    }

    func nightShiftActive(at date: Date) -> Bool {
        guard let n = nightShift else { return false }
        return date >= n.start && date < n.end
    }

    func buildSpeed(at date: Date, calendar: Calendar = .current) -> Double {
        vigorMultiplier(at: date, calendar: calendar) * (nightShiftActive(at: date) ? Balance.nightShiftMultiplier : 1)
            * buildMultiplier(roster(at: date, calendar: calendar)) * swarmBoost(.building)
    }

    var ripenPerHourBase: Double {
        Balance.baseRipenPerHour * (1 + Balance.ripenBonusPerGalleryLevel * Double(level(.ripeningGallery)))
    }

    /// The next moment after `date` at which a speed changes.
    private func nextSpeedChange(after date: Date, calendar: Calendar) -> Date {
        var t = GameState.dayEnd(of: date, calendar: calendar)
        if let n = nightShift {
            if n.start > date { t = min(t, n.start) }
            if n.end > date { t = min(t, n.end) }
        }
        return t
    }

    /// When a build will be done if nothing else changes.
    func projectedFinish(of build: Build, calendar: Calendar = .current) -> Date {
        var t = clock
        var left = build.remainingWork
        for _ in 0..<64 where left > 0 {
            let until = nextSpeedChange(after: t, calendar: calendar)
            let speed = buildSpeed(at: t, calendar: calendar)
            let can = until.timeIntervalSince(t) * speed
            if can >= left { return t.addingTimeInterval(left / speed) }
            left -= can
            t = until
        }
        return t.addingTimeInterval(left)
    }

    // MARK: Time

    /// Moves the hive forward to `now`. `lockOnSince` is when the Instagram lock
    /// was last switched on, or nil while it is off; locked hours earn pollen.
    ///
    /// A wintering hive stands still (Winter.swift), and a hive nobody has opened for
    /// three days runs up to that moment and then clusters by itself.
    @discardableResult
    mutating func advance(to now: Date, lockOnSince: Date? = nil, calendar: Calendar = .current) -> [GameEvent] {
        migrate()
        if isWintering { return [] }
        guard let stop = clusterDue(by: now) else { return pass(to: now, lockOnSince: lockOnSince, calendar: calendar) }
        let events = stop > clock ? pass(to: stop, lockOnSince: lockOnSince, calendar: calendar) : []
        beginCluster(at: stop, auto: true)
        return events
    }

    /// The hive's time passing from `clock` to `now`.
    private mutating func pass(to now: Date, lockOnSince: Date?, calendar: Calendar) -> [GameEvent] {
        var events: [GameEvent] = []
        guard now > clock else { return events }
        let before = clock

        // Missed days are settled first, from the honey there was when they were missed.
        settleStreak(upTo: now, calendar: calendar, events: &events)

        var guardCount = 0
        while clock < now && guardCount < 10_000 {
            guardCount += 1
            settleAges(at: clock, calendar: calendar)
            let roster = roster(at: clock, calendar: calendar)
            var until = min(now, nextSpeedChange(after: clock, calendar: calendar))
            if let nextTrip = trips.map(\.returnsAt).filter({ $0 > clock }).min() { until = min(until, nextTrip) }
            let speed = buildSpeed(at: clock, calendar: calendar)
            // Stop at the first build to finish, so a freed team isn't counted twice.
            if let least = (builds.map(\.remainingWork) + (clears ?? []).map(\.remainingWork)).min(), least > 0 {
                until = min(until, clock.addingTimeInterval(least / speed))
            }
            let dt = max(0, until.timeIntervalSince(clock))
            let hours = dt / 3600
            let vigorNow = vigorMultiplier(at: clock, calendar: calendar)

            // Builders.
            let finishedBefore = tally.buildsFinished.count
            noteNightWork(dt: dt, speed: speed)
            for i in builds.indices { builds[i].remainingWork -= dt * speed }
            for build in builds where build.remainingWork <= 0.001 { finish(build, events: &events) }
            builds.removeAll { $0.remainingWork <= 0.001 }
            if var list = clears {
                for i in list.indices { list[i].remainingWork -= dt * speed }
                for done in list where done.remainingWork <= 0.001 {
                    let look = (obstacles ?? []).first { $0.id == done.obstacleID }?.look ?? 0
                    obstacles = (obstacles ?? []).filter { $0.id != done.obstacleID }
                    let pollenBack = min(Balance.clearing(look).pollen, max(0, pollenCap - pollen))
                    pollen += pollenBack
                    events.append(.cleared(pollen: pollenBack))
                }
                list.removeAll { $0.remainingWork <= 0.001 }
                clears = list
            }
            noteNightFinished(since: finishedBefore)

            // Receivers ripen nectar into honey, in the cells. Ripe honey waits there to be
            // collected and keeps its room, so waiting foragers unload only into what is left.
            let pool = nectar + nectarWaiting
            let ripened = max(0, min(nectar, ripenPerHourBase * vigorNow * ripenMultiplier(roster) * swarmBoost(.ripening) * hours))
            ripeHoney = waiting(.honey) + ripened
            tally.honeyRipened += ripened
            settleNectar(pool - ripened)

            // Locked hours become pollen, which waits at the Queen's Chamber.
            if let since = lockOnSince, until > since {
                let lockedHours = until.timeIntervalSince(max(clock, since)) / 3600
                let earned = max(0, min(lockedHours * Balance.pollenPerLockedHour * swarmBoost(.pollen), hold(.pollen) - waiting(.pollen)))
                pollenWaiting = waiting(.pollen) + earned
                tally.pollenEarned += earned
            }

            // Nurses raise brood on pollen.
            let nursery = level(.broodNursery)
            if nursery > 0, bees < beeCap, pollen > 0 {
                let rate = Balance.hatchPerHourPerNurseryLevel * Double(nursery) * vigorNow * hatchMultiplier(roster) * swarmBoost(.hatching)
                let raised = min(rate * hours, pollen / Balance.pollenPerBee, Double(beeCap - bees) - broodProgress)
                if raised > 0 {
                    pollen -= raised * Balance.pollenPerBee
                    broodProgress += raised
                    let hatched = Int(broodProgress + 1e-9)
                    if hatched > 0 {
                        bees += hatched
                        noteHatched(hatched, at: clock, calendar: calendar)
                        broodProgress -= Double(hatched)
                        tally.beesHatched += hatched
                        events.append(.beesHatched(hatched))
                    }
                }
            }

            // Rounding can leave it a hair below zero, which would show as -1.
            pollen = max(0, pollen)

            clock = until

            // Foragers home.
            for trip in trips where trip.returnsAt <= clock {
                settleNectar(nectar + nectarWaiting + trip.nectar)
                events.append(.foragersReturned(scout: trip.scout, nectar: trip.nectar))
                scoutCameHome(trip, calendar: calendar)
            }
            trips.removeAll { $0.returnsAt <= clock }
        }
        clock = now
        if let n = nightShift, n.end <= now { nightShift = nil }
        settleWeek(now: now, calendar: calendar)
        settleSeason(now: now, calendar: calendar)
        settleSwarm(from: before, now: now, calendar: calendar)
        sweepFieldGuide(now: now, calendar: calendar)
        settleFirstWeek(now: now, calendar: calendar)
        return events
    }

    // MARK: The comb

    /// Whether a cell is part of the comb and free to build on (ignoring what stands there).
    static func isBuildable(_ hex: Hex) -> Bool {
        hex.distance(to: .zero) <= Balance.combRadius && hex.distance(to: Balance.gate) > Balance.gateClearance
    }

    /// The cells taken by structures and obstacles, leaving out one structure (the one being moved).
    func occupiedCells(except id: UUID? = nil) -> Set<Hex> {
        var taken = Set<Hex>()
        for s in structures where s.id != id { taken.formUnion(s.cells) }
        for o in obstacles ?? [] { taken.formUnion(o.cells) }
        return taken
    }

    /// Whether `kind` fits with its anchor on `at`: every cell on the comb, off the gate, and free.
    func fits(_ kind: StructureKind, at: Hex, moving id: UUID? = nil) -> Bool {
        let taken = occupiedCells(except: id)
        return Balance.footprint(kind).allSatisfy { GameState.isBuildable($0 + at) && !taken.contains($0 + at) }
    }

    /// A free spot for a new `kind`, as close to the middle of the hive as there is, or nil if the comb is full.
    func suggestedSpot(for kind: StructureKind) -> Hex? {
        let taken = occupiedCells()
        // One free cell is kept between chambers, so bees can walk around them.
        var crowded = taken
        if !kind.isInstant { for hex in taken { for n in Hex.neighbors { crowded.insert(hex + n) } } }
        var best: Hex?
        var bestScore = Int.max
        for q in -Balance.combRadius...Balance.combRadius {
            for r in -Balance.combRadius...Balance.combRadius {
                let at = Hex(q, r)
                let cells = Balance.footprint(kind).map { $0 + at }
                guard cells.allSatisfy({ GameState.isBuildable($0) && !crowded.contains($0) }) else { continue }
                // Near the middle, and a little toward the gate so new chambers show on screen.
                let hidden = cells.filter { isBehindQueensChamber($0) }.count
                let score = at.distance(to: .zero) * 10 + at.distance(to: Balance.gate) + hidden * 1000
                if score < bestScore { best = at; bestScore = score }
            }
        }
        if best == nil, !kind.isInstant {
            // No roomy spot left: accept one that touches its neighbours.
            for q in -Balance.combRadius...Balance.combRadius {
                for r in -Balance.combRadius...Balance.combRadius where fits(kind, at: Hex(q, r)) {
                    let score = Hex(q, r).distance(to: .zero)
                    if score < bestScore { best = Hex(q, r); bestScore = score }
                }
            }
        }
        return best
    }

    /// The Queen's Chamber is so tall that it covers the cells behind it on screen, more of them
    /// at each level. Something new there would be out of sight.
    func isBehindQueensChamber(_ hex: Hex) -> Bool {
        guard let queen = structures.first(where: { $0.kind == .queensChamber }) else { return false }
        let rows = queen.at.r - hex.r
        // Every row back is also half a cell to the side.
        let aside = abs(2 * (hex.q - queen.at.q) - rows)
        return rows >= 1 && rows <= Balance.rowsHidden(chamberLevel: queen.level) && aside <= 3
    }

    /// Gives a hive saved before chambers had places its comb: the old chambers at
    /// fixed spots, twigs and pebbles around them. Newer saves only get their big rocks, once.
    mutating func migrate() {
        defer { if rocksLaid == nil { layRocks() } }
        guard placed == nil else { return }
        var list: [Structure] = []
        var known = levels
        for build in builds where known[build.kind] == nil { known[build.kind] = 0 }
        for kind in StructureKind.allCases {
            guard let level = known[kind], let at = Balance.legacyPlaces[kind] else { continue }
            list.append(Structure(kind: kind, level: level, at: at))
        }
        if !list.contains(where: { $0.kind == .queensChamber }) { list = Balance.startingStructures }
        for i in builds.indices where builds[i].structureID == nil {
            builds[i].structureID = list.first { $0.kind == builds[i].kind }?.id
        }
        placed = list
        obstacles = Balance.startingObstacles
        levels = [:]
        schema = 2
    }

    // MARK: Building

    enum BuildBlock: Equatable {
        case maxLevel
        case building
        case noFreeBuilders
        case notEnoughHoney(short: Double)
        /// The Queen's Chamber must reach this level first.
        case needsChamber(level: Int)
        /// The chamber needs these structures at these levels first.
        case needs([StructureKind: Int])
        /// The hive already holds as many of these as the Queen's Chamber allows.
        /// `nextAt` is the chamber level that allows one more, if any does.
        case atLimit(count: Int, nextAt: Int?)
        /// The spot is off the comb, on the gate, or taken.
        case doesNotFit
    }

    /// Why another `kind` can't be added right now, or nil if it can (placement aside).
    func placeBlock(_ kind: StructureKind) -> BuildBlock? {
        let chamber = level(.queensChamber)
        let limit = Balance.maxCount(kind, chamberLevel: chamber)
        if countTowardLimit(kind) >= limit {
            let nextAt = (chamber + 1...Balance.maxLevel + 1).first { $0 <= Balance.maxLevel && Balance.maxCount(kind, chamberLevel: $0) > countTowardLimit(kind) }
            return .atLimit(count: limit, nextAt: nextAt)
        }
        if !kind.isInstant, freeBuilderTeams == 0 { return .noFreeBuilders }
        let cost = Balance.cost(kind, toLevel: 1)
        if honey < cost.honey { return .notEnoughHoney(short: cost.honey - honey) }
        return nil
    }

    /// Why this structure can't be upgraded right now, or nil if it can.
    func upgradeBlock(_ id: UUID) -> BuildBlock? {
        guard let s = structure(id) else { return .maxLevel }
        if build(for: id) != nil || s.level == 0 { return .building }
        let next = s.level + 1
        if next > Balance.maxLevel(s.kind) { return .maxLevel }
        if s.kind == .queensChamber {
            let missing = Balance.chamberNeeds(forLevel: next).filter { level($0.key) < $0.value }
            if !missing.isEmpty { return .needs(missing) }
        } else if next > level(.queensChamber) {
            return .needsChamber(level: next)
        }
        if freeBuilderTeams == 0 { return .noFreeBuilders }
        let cost = Balance.cost(s.kind, toLevel: next)
        if honey < cost.honey { return .notEnoughHoney(short: cost.honey - honey) }
        return nil
    }

    /// Sets a new `kind` down at `at` and starts building it. Honey is spent here, not before.
    /// `work` replaces the usual build time (the intro uses a few seconds). Call `advance(to:)` first.
    @discardableResult
    mutating func place(_ kind: StructureKind, at: Hex, variant: Int? = nil, now: Date, work: TimeInterval? = nil) -> BuildBlock? {
        if let block = placeBlock(kind) { return block }
        guard fits(kind, at: at) else { return .doesNotFit }
        // A season's flowers can only be set down by a hive that earned them.
        if kind == .decoration, let variant, !ownsDecoration(variant) { return .doesNotFit }
        let cost = Balance.cost(kind, toLevel: 1)
        honey -= cost.honey
        var s = Structure(kind: kind, level: kind.isInstant ? 1 : 0, at: at)
        if kind == .decoration { s.variant = variant ?? 0 }
        placed = structures + [s]
        if !kind.isInstant {
            let seconds = work ?? cost.seconds
            builds.append(Build(structureID: s.id, kind: kind, toLevel: 1, startedAt: now, totalWork: seconds, remainingWork: seconds))
        }
        return nil
    }

    /// Starts upgrading a structure. Call `advance(to:)` first.
    @discardableResult
    mutating func upgrade(_ id: UUID, now: Date, work: TimeInterval? = nil) -> BuildBlock? {
        if let block = upgradeBlock(id) { return block }
        guard let s = structure(id) else { return .maxLevel }
        let cost = Balance.cost(s.kind, toLevel: s.level + 1)
        honey -= cost.honey
        // Builders empty a chamber before they work on it. What does not fit stays put.
        for what in Harvest.allCases where what.chamber == s.kind { collect(what) }
        let seconds = work ?? cost.seconds
        builds.append(Build(structureID: id, kind: s.kind, toLevel: s.level + 1, startedAt: now, totalWork: seconds, remainingWork: seconds))
        return nil
    }

    /// Moves a structure. Free, allowed at any time, and a build in progress carries on.
    @discardableResult
    mutating func move(_ id: UUID, to: Hex) -> Bool {
        guard var list = placed, let i = list.firstIndex(where: { $0.id == id }), fits(list[i].kind, at: to, moving: id) else { return false }
        list[i].at = to
        placed = list
        return true
    }

    /// Takes a wall piece or decoration off the comb. Half its honey comes back.
    @discardableResult
    mutating func remove(_ id: UUID) -> Bool {
        guard let s = structure(id), s.kind.isInstant else { return false }
        placed = structures.filter { $0.id != id }
        honey = min(honeyCap, honey + Balance.cost(s.kind, toLevel: 1).honey / 2)
        return true
    }

    private mutating func finish(_ build: Build, events: inout [GameEvent]) {
        if var list = placed, let i = list.firstIndex(where: { $0.id == build.structureID }) {
            list[i].level = build.toLevel
            placed = list
        }
        tally.buildsFinished.append(build.kind)
        events.append(.buildFinished(build.kind, level: build.toLevel))
    }

    /// Finishes a build at once for one royal jelly (`free` is for the intro's first one).
    @discardableResult
    mutating func finishNow(_ buildID: UUID, free: Bool = false) -> Bool {
        guard free || royalJelly > 0, let i = builds.firstIndex(where: { $0.id == buildID }) else { return false }
        if !free { royalJelly -= 1 }
        var events: [GameEvent] = []
        finish(builds.remove(at: i), events: &events)
        return true
    }

    // MARK: Clearing ground

    func clearBlock(_ obstacleID: UUID) -> BuildBlock? {
        if (clears ?? []).contains(where: { $0.obstacleID == obstacleID }) { return .building }
        if freeBuilderTeams == 0 { return .noFreeBuilders }
        let price = clearPrice(obstacleID)
        if honey < price.honey { return .notEnoughHoney(short: price.honey - honey) }
        return nil
    }

    private func clearPrice(_ obstacleID: UUID) -> (honey: Double, seconds: TimeInterval, pollen: Double) {
        Balance.clearing((obstacles ?? []).first { $0.id == obstacleID }?.look ?? 0)
    }

    /// Lays the ruins and the big rocks on whatever ground is free. Every hive gets them once: a new one when it
    /// starts, an older one the next time it is opened. Never against a chamber or on its door.
    mutating func layRocks() {
        rocksLaid = true
        let near = Set(structures.flatMap { $0.cells.flatMap { cell in [cell] + Hex.neighbors.map { cell + $0 } } })
        var taken = occupiedCells()
        func lay(_ look: Int, _ at: Hex) -> Bool {
            let new = Obstacle(look: look, at: at)
            guard new.cells.allSatisfy({ GameState.isBuildable($0) && !taken.contains($0) && !near.contains($0) }) else { return false }
            obstacles = (obstacles ?? []) + [new]
            taken.formUnion(new.cells)
            return true
        }
        for (look, places) in Balance.ruinPlaces { _ = places.first { lay(look, $0) } }
        var laid = 0
        for place in Balance.rockPlaces where laid < Balance.rockCount && lay(place.look, place.at) { laid += 1 }
    }

    /// Sends a builder team to clear a twig, a leaf, a rock. Pays a little pollen when done.
    @discardableResult
    mutating func clear(_ obstacleID: UUID) -> BuildBlock? {
        guard (obstacles ?? []).contains(where: { $0.id == obstacleID && $0.ruin == nil }) else { return .doesNotFit }
        if let block = clearBlock(obstacleID) { return block }
        let price = clearPrice(obstacleID)
        honey -= price.honey
        clears = (clears ?? []) + [Clearing(obstacleID: obstacleID, totalWork: price.seconds, remainingWork: price.seconds)]
        return nil
    }

    // MARK: Ruins

    /// Why this ruin can't be repaired right now, or nil if it can.
    func repairBlock(_ obstacleID: UUID) -> BuildBlock? {
        guard let kind = (obstacles ?? []).first(where: { $0.id == obstacleID })?.ruin else { return .doesNotFit }
        if freeBuilderTeams == 0 { return .noFreeBuilders }
        let cost = Balance.repair(kind)
        if honey < cost.honey { return .notEnoughHoney(short: cost.honey - honey) }
        return nil
    }

    /// Starts bringing an old chamber back: from here on it is a structure like any other, at
    /// level 0 until the builders are done. Call `advance(to:)` first.
    @discardableResult
    mutating func repair(_ obstacleID: UUID, now: Date) -> BuildBlock? {
        if let block = repairBlock(obstacleID) { return block }
        guard let old = (obstacles ?? []).first(where: { $0.id == obstacleID }), let kind = old.ruin else { return .doesNotFit }
        let cost = Balance.repair(kind)
        honey -= cost.honey
        obstacles?.removeAll { $0.id == obstacleID }
        let s = Structure(kind: kind, level: 0, at: old.at, restored: true)
        placed = structures + [s]
        builds.append(Build(structureID: s.id, kind: kind, toLevel: 1, startedAt: now, totalWork: cost.seconds, remainingWork: cost.seconds))
        return nil
    }

    // MARK: Tasks

    static let scoutNames = ["Juniper", "Clover", "Sage", "Poppy", "Linden", "Aster", "Tansy", "Bramble", "Yarrow", "Hazel"]

    /// Makes today's tasks from the repeating habits, once per day.
    mutating func prepareDay(now: Date, calendar: Calendar = .current) {
        let today = GameState.day(of: now, calendar: calendar)
        for habit in habits where !tasks.contains(where: { $0.habitID == habit.id && $0.day == today })
            && !isSkipped(habit.id, on: today) {
            tasks.append(TaskItem(title: habit.title, confirm: habit.confirm, measure: habit.measure,
                                  day: today, createdAt: now, plannedAhead: true, habitID: habit.id))
        }
        // Old days' tasks are kept for a month, for the journal.
        tasks.removeAll { GameState.days(from: $0.day, to: today, calendar: calendar) > 31 }
    }

    /// Adds a task for today, or for tomorrow when written in the evening journal.
    @discardableResult
    mutating func addTask(title: String, forTomorrow: Bool = false, repeats: Bool = false,
                          measure: Measure? = nil, now: Date, calendar: Calendar = .current) -> TaskItem {
        let today = GameState.day(of: now, calendar: calendar)
        let day = forTomorrow ? GameState.day(of: GameState.dayEnd(of: now, calendar: calendar).addingTimeInterval(60), calendar: calendar) : today
        let confirm: Confirmation = measure == nil ? .selfReported : .measured
        var task = TaskItem(title: title, confirm: confirm, measure: measure, day: day, createdAt: now, plannedAhead: forTomorrow)
        if repeats {
            let habit = Habit(title: title, confirm: confirm, measure: measure)
            habits.append(habit)
            task.habitID = habit.id
        }
        tasks.append(task)
        return task
    }

    /// Removes a task that isn't done yet (and its habit, if `stopRepeating`).
    mutating func removeTask(_ id: UUID, stopRepeating: Bool = false) {
        guard let task = tasks.first(where: { $0.id == id }), !task.isDone else { return }
        tasks.removeAll { $0.id == id }
        if records?.focus?.taskID == id { records?.focus = nil }
        if stopRepeating, let habitID = task.habitID { habits.removeAll { $0.id == habitID } }
    }

    /// Moves an unfinished task from an earlier day to tomorrow (the journal's "carry over").
    mutating func carryOver(_ id: UUID, now: Date, calendar: Calendar = .current) {
        guard let i = tasks.firstIndex(where: { $0.id == id }), !tasks[i].isDone, tasks[i].habitID == nil else { return }
        tasks[i].day = GameState.day(of: GameState.dayEnd(of: now, calendar: calendar).addingTimeInterval(60), calendar: calendar)
        tasks[i].plannedAhead = true
    }

    func tasks(on day: String) -> [TaskItem] { tasks.filter { $0.day == day } }

    /// The hive is asleep from being put to bed (or from the target bedtime) until the morning report.
    func isAsleep(at now: Date, calendar: Calendar = .current) -> Bool {
        if inBedSince != nil { return true }
        return now >= bedtime(forDayOf: now, calendar: calendar)
    }

    enum TickResult: Equatable {
        case sent(ForagerTrip)
        case alreadyDone
        case notToday
        /// Measured tasks are confirmed by the phone, not by a tap.
        case needsMeasurement
        /// Proven tasks are finished with their focus timer or photo, not by a tap.
        case needsProof
        case hiveAsleep
        case tooNew(until: Date)
        case tooSoon(until: Date)
    }

    /// Whether a self-reported task can be ticked right now, and if not, why.
    func tickBlock(_ task: TaskItem, now: Date, calendar: Calendar = .current) -> TickResult? {
        if task.isDone { return .alreadyDone }
        if task.day != GameState.day(of: now, calendar: calendar) { return .notToday }
        if task.confirm == .measured { return .needsMeasurement }
        if task.confirm == .proven { return .needsProof }
        if isAsleep(at: now, calendar: calendar) { return .hiveAsleep }
        let ready = task.createdAt.addingTimeInterval(Balance.minAgeBeforeTick)
        if !task.plannedAhead, now < ready { return .tooNew(until: ready) }
        if let last = lastTickAt {
            let next = last.addingTimeInterval(Balance.minGapBetweenTicks)
            if now < next { return .tooSoon(until: next) }
        }
        return nil
    }

    /// Ticks a self-reported task and sends foragers out. `tripMinutes` is for tests.
    @discardableResult
    mutating func tick(_ id: UUID, now: Date, tripMinutes: Int? = nil, calendar: Calendar = .current) -> TickResult {
        guard let i = tasks.firstIndex(where: { $0.id == id }) else { return .alreadyDone }
        if let block = tickBlock(tasks[i], now: now, calendar: calendar) { return block }
        lastTickAt = now
        return .sent(complete(at: i, now: now, tripMinutes: tripMinutes, calendar: calendar))
    }

    /// The intro's first tick: no waiting, the hive counts as awake, and the foragers are back in
    /// `tripSeconds`. Only works while the intro is running, so later tasks keep the honest rules.
    @discardableResult
    mutating func introTick(_ id: UUID, now: Date, tripSeconds: TimeInterval = 10, calendar: Calendar = .current) -> ForagerTrip? {
        guard intro?.done == false, let i = tasks.firstIndex(where: { $0.id == id }), !tasks[i].isDone else { return nil }
        var trip = complete(at: i, now: now, tripMinutes: 1, calendar: calendar)
        trip.returnsAt = now.addingTimeInterval(tripSeconds)
        if let t = trips.firstIndex(where: { $0.id == trip.id }) { trips[t] = trip }
        return trip
    }

    /// Tops honey up to `amount` during the intro, so no step can stall.
    mutating func introTopUp(honey amount: Double) {
        guard intro?.done == false else { return }
        honey = min(honeyCap, max(honey, amount))
    }

    mutating func setIntro(step: Int, done: Bool = false) {
        intro = IntroProgress(step: step, done: done)
    }

    /// Marks today's task for `measure` as done, because the phone confirmed it.
    /// Returns nil when there is no such open task today.
    @discardableResult
    mutating func confirmMeasured(_ measure: Measure, now: Date, tripMinutes: Int? = nil, calendar: Calendar = .current) -> ForagerTrip? {
        let today = GameState.day(of: now, calendar: calendar)
        guard let i = tasks.firstIndex(where: { $0.measure == measure && $0.day == today && !$0.isDone }) else { return nil }
        return complete(at: i, now: now, tripMinutes: tripMinutes, calendar: calendar)
    }

    /// Also used by the focus timer and photo proof (Proof.swift).
    mutating func complete(at i: Int, now: Date, tripMinutes: Int?, calendar: Calendar) -> ForagerTrip {
        // Doing something wakes a wintering hive.
        wakeFromWinter(now: now, calendar: calendar)
        let today = GameState.day(of: now, calendar: calendar)
        var pay = Balance.nectar(for: tasks[i].confirm, plannedAhead: tasks[i].plannedAhead)
        var fullPay = true
        if tasks[i].confirm == .selfReported {
            let doneToday = tasks.filter { $0.day == today && $0.isDone && $0.confirm == .selfReported }.count
            if doneToday >= Balance.selfReportedFullPayPerDay { pay = Balance.selfReportedOverLimitNectar; fullPay = false }
        }
        // A habit kept a week pays a bonus.
        if let habitID = tasks[i].habitID, let h = habits.firstIndex(where: { $0.id == habitID }) {
            let gap = habits[h].lastDoneDay.map { GameState.days(from: $0, to: today, calendar: calendar) }
            if gap != 0 {
                habits[h].run = gap == 1 ? habits[h].run + 1 : 1
                habits[h].lastDoneDay = today
                if habits[h].run % 7 == 0 { pay += Balance.habitWeekBonusNectar }
            }
        }
        pay *= (1 + foragerBonus(at: now, calendar: calendar)) * swarmBoost(.nectar)
        pay *= 1 + flowBonus(at: now, calendar: calendar)
        pay = pay.rounded()
        if fullPay { earnPetals(.task, now: now, calendar: calendar) }
        tasks[i].completedAt = now
        tasks[i].nectarPaid = pay
        // Only something the user did on purpose keeps the streak; synced sleep does not.
        if tasks[i].confirm != .measured { markAction(now: now, calendar: calendar) }
        return sendForagers(nectar: pay, title: tasks[i].title, now: now, tripMinutes: tripMinutes)
    }

    private mutating func sendForagers(nectar: Double, title: String, now: Date, tripMinutes: Int?) -> ForagerTrip {
        let minutes = tripMinutes ?? Int.random(in: Balance.tripMinutes)
        let names = scouts.map(\.name)
        let scout = names[(trips.count + tasks.filter(\.isDone).count) % names.count]
        var trip = ForagerTrip(scout: scout, nectar: nectar, leftAt: now,
                               returnsAt: now.addingTimeInterval(Double(minutes) * 60), taskTitle: title)
        if introDone { trip.patchID = pickPatch(for: scout) }
        trips.append(trip)
        return trip
    }

    // MARK: Streak

    /// Records today's deliberate action. Pays royal jelly at milestones.
    mutating func markAction(now: Date, calendar: Calendar = .current) {
        let today = GameState.day(of: now, calendar: calendar)
        guard streak.lastActionDay != today else { return }
        streak.count += 1
        streak.best = max(streak.best, streak.count)
        streak.lastActionDay = today
        earnPetals(.streakDay, now: now, calendar: calendar)
        if Balance.streakMilestones.contains(streak.count), !streak.milestonesPaid.contains(streak.count) {
            streak.milestonesPaid.append(streak.count)
            royalJelly += Balance.royalJellyPerMilestone
        }
        sendSwarmScouts(now: now, calendar: calendar)
    }

    /// A streak milestone reached today that the hive screen should celebrate, if any.
    func milestoneToday(now: Date, calendar: Calendar = .current) -> Int? {
        guard streak.lastActionDay == GameState.day(of: now, calendar: calendar),
              Balance.streakMilestones.contains(streak.count) else { return nil }
        return streak.count
    }

    /// Days with no action cost honey from the reserves, or end the streak.
    private mutating func settleStreak(upTo now: Date, calendar: Calendar, events: inout [GameEvent]) {
        guard streak.count > 0, let last = streak.lastActionDay else { return }
        let today = GameState.day(of: now, calendar: calendar)
        let missed = GameState.days(from: last, to: today, calendar: calendar) - 1
        guard missed > 0 else { return }
        for _ in 0..<missed {
            let cost = max(Balance.missedDayMinHoney, honey * Balance.missedDayHoneyShare)
            if honey >= cost {
                honey -= cost
                tally.reservesUsed += cost
                events.append(.streakSaved(honey: cost))
            } else {
                events.append(.streakLost(was: streak.count))
                tally.streakLost = true
                streak.count = 0
                streak.lastActionDay = nil
                return
            }
        }
        // The missed days are paid for; the streak now needs an action today.
        streak.lastActionDay = GameState.day(of: GameState.dayEnd(of: now, calendar: calendar).addingTimeInterval(-86400 - 60), calendar: calendar)
    }

    // MARK: Evening and morning

    func journalEntry(on day: String) -> JournalEntry? { journal.first { $0.day == day } }

    /// Seals today's journal entry. Pays as a proven task, once a day, and counts for the streak.
    @discardableResult
    mutating func sealJournal(wentWell: String, gotInTheWay: String, now: Date, tripMinutes: Int? = nil,
                              calendar: Calendar = .current) -> ForagerTrip? {
        let today = GameState.day(of: now, calendar: calendar)
        if let i = journal.firstIndex(where: { $0.day == today }) {
            journal[i].wentWell = wentWell
            journal[i].gotInTheWay = gotInTheWay
            return nil
        }
        wakeFromWinter(now: now, calendar: calendar)
        journal.append(JournalEntry(day: today, wentWell: wentWell, gotInTheWay: gotInTheWay, sealedAt: now))
        markAction(now: now, calendar: calendar)
        earnPetals(.journal, now: now, calendar: calendar)
        var pay = Balance.nectar(for: .proven, plannedAhead: false)
        pay = (pay * (1 + foragerBonus(at: now, calendar: calendar)) * swarmBoost(.nectar) * (1 + flowBonus(at: now, calendar: calendar))).rounded()
        return sendForagers(nectar: pay, title: "Evening journal", now: now, tripMinutes: tripMinutes)
    }

    /// Puts the hive to bed. On time, the builders work a night shift at double
    /// speed until the target wake time. Returns whether it was on time.
    @discardableResult
    mutating func putToBed(now: Date, calendar: Calendar = .current) -> Bool {
        guard inBedSince == nil else { return nightShift != nil }
        inBedSince = now
        let target = bedtime(forDayOf: now, calendar: calendar)
        let onTime = now >= target.addingTimeInterval(-Balance.bedEarlyWindow)
            && now <= target.addingTimeInterval(Balance.bedLateWindow)
        bedOnTime = onTime
        if onTime {
            nightShift = NightShift(start: now, end: GameState.next(minutes: targets.wakeMinutes, after: now, calendar: calendar))
            confirmMeasured(.bedtimeKept, now: now, calendar: calendar)
        }
        return onTime
    }

    /// Whether today's morning report is still to be shown.
    func morningReportDue(now: Date, calendar: Calendar = .current) -> Bool {
        lastReportDay != GameState.day(of: now, calendar: calendar)
    }

    /// Wakes the hive: sets today's vigor from last night's sleep and returns the
    /// morning report. Call `advance(to:)` first. Returns nil if already done today.
    mutating func wake(now: Date, sleep: SleepSummary?, calendar: Calendar = .current) -> MorningReport? {
        let today = GameState.day(of: now, calendar: calendar)
        guard lastReportDay != today else { return nil }
        let isFirstDay = lastReportDay == nil
        lastReportDay = today
        let keptNightShift = bedOnTime
        bedOnTime = false
        let wasInBed = inBedSince
        inBedSince = nil
        if var n = nightShift, n.end > now { n.end = now; nightShift = n }

        // With no tracker, tapping the hive to bed and awake stands in for sleep data.
        var night = sleep
        if night == nil, let bed = wasInBed, now.timeIntervalSince(bed) > 3 * 3600, now.timeIntervalSince(bed) < 16 * 3600 {
            night = SleepSummary(source: .manual, bedtime: bed, wake: now, asleepSeconds: now.timeIntervalSince(bed))
        }
        prepareDay(now: now, calendar: calendar)
        setVigor(from: night, now: now, calendar: calendar)
        var report = MorningReport(day: today, vigor: vigor ?? Vigor(level: .resting, day: today, score: 0),
                                   sleep: night, tally: isFirstDay ? Tally() : tally,
                                   nightShiftKept: keptNightShift, streak: streak.count, isFirstDay: isFirstDay)
        tally = Tally()
        if !isFirstDay { report.colony = takeColonyNews(now: now, nightShiftKept: keptNightShift, calendar: calendar) }
        return report
    }

    /// Sets (or raises) today's vigor from a night's sleep. Sleep that syncs
    /// later in the day can still raise it. Also confirms the sleep-goal task.
    mutating func setVigor(from sleep: SleepSummary?, now: Date, calendar: Calendar = .current) {
        let today = GameState.day(of: now, calendar: calendar)
        let first = vigor?.day != today
        guard let sleep else {
            if first { vigor = Vigor(level: .resting, day: today, score: 0); thrivingRun = 0 }
            return
        }
        if sleep.asleepSeconds >= targets.goalHours * 3600 * 0.98 {
            confirmMeasured(.sleepGoal, now: now, calendar: calendar)
        }
        let score = VigorScore.score(sleep, targets: targets, calendar: calendar)
        var level = VigorScore.level(score: score, source: sleep.source)
        let runBefore = first ? thrivingRun : max(0, thrivingRun - ((vigor?.level ?? .resting) >= .thriving ? 1 : 0))
        if level >= .thriving, runBefore + 1 >= 3 { level = .peak }
        if !first, let current = vigor, current.level >= level, current.score >= score { return }
        thrivingRun = level >= .thriving ? runBefore + 1 : 0
        vigor = Vigor(level: level, day: today, score: score)
        if level >= .steady { earnPetals(.steadyNight, now: now, calendar: calendar) }
    }
}
