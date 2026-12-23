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
    @discardableResult
    mutating func advance(to now: Date, lockOnSince: Date? = nil, calendar: Calendar = .current) -> [GameEvent] {
        var events: [GameEvent] = []
        guard now > clock else { return events }

        // Missed days are settled first, from the honey there was when they were missed.
        settleStreak(upTo: now, calendar: calendar, events: &events)

        var guardCount = 0
        while clock < now && guardCount < 10_000 {
            guardCount += 1
            var until = min(now, nextSpeedChange(after: clock, calendar: calendar))
            if let nextTrip = trips.map(\.returnsAt).filter({ $0 > clock }).min() { until = min(until, nextTrip) }
            let speed = buildSpeed(at: clock, calendar: calendar)
            // Stop at the first build to finish, so a freed team isn't counted twice.
            if let least = builds.map(\.remainingWork).min(), least > 0 {
                until = min(until, clock.addingTimeInterval(least / speed))
            }
            let dt = max(0, until.timeIntervalSince(clock))
            let hours = dt / 3600
            let vigorNow = vigorMultiplier(at: clock, calendar: calendar)

            // Builders.
            for i in builds.indices { builds[i].remainingWork -= dt * speed }
            for build in builds where build.remainingWork <= 0.001 {
                levels[build.kind] = build.toLevel
                tally.buildsFinished.append(build.kind)
                events.append(.buildFinished(build.kind, level: build.toLevel))
            }
            builds.removeAll { $0.remainingWork <= 0.001 }

            // Receivers ripen nectar into honey. Waiting foragers unload as room appears.
            let pool = nectar + nectarWaiting
            let ripened = max(0, min(pool, ripenPerHourBase * vigorNow * hours, honeyCap - honey))
            honey += ripened
            tally.honeyRipened += ripened
            settleNectar(pool - ripened)

            // Locked hours become pollen.
            if let since = lockOnSince, until > since {
                let lockedHours = until.timeIntervalSince(max(clock, since)) / 3600
                let earned = max(0, min(lockedHours * Balance.pollenPerLockedHour, pollenCap - pollen))
                pollen += earned
                tally.pollenEarned += earned
            }

            // Nurses raise brood on pollen.
            let nursery = level(.broodNursery)
            if nursery > 0, bees < beeCap, pollen > 0 {
                let rate = Balance.hatchPerHourPerNurseryLevel * Double(nursery) * vigorNow
                let raised = min(rate * hours, pollen / Balance.pollenPerBee, Double(beeCap - bees) - broodProgress)
                if raised > 0 {
                    pollen -= raised * Balance.pollenPerBee
                    broodProgress += raised
                    let hatched = Int(broodProgress + 1e-9)
                    if hatched > 0 {
                        bees += hatched
                        broodProgress -= Double(hatched)
                        tally.beesHatched += hatched
                        events.append(.beesHatched(hatched))
                    }
                }
            }

            clock = until

            // Foragers home.
            for trip in trips where trip.returnsAt <= clock {
                settleNectar(nectar + nectarWaiting + trip.nectar)
                events.append(.foragersReturned(scout: trip.scout, nectar: trip.nectar))
            }
            trips.removeAll { $0.returnsAt <= clock }
        }
        clock = now
        if let n = nightShift, n.end <= now { nightShift = nil }
        return events
    }

    /// Puts as much nectar as fits into the cells and leaves the rest with waiting foragers.
    private mutating func settleNectar(_ total: Double) {
        nectar = min(nectarCap, max(0, total))
        nectarWaiting = max(0, total - nectar)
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
    }

    /// Why `kind` can't be built or upgraded right now, or nil if it can.
    func buildBlock(_ kind: StructureKind) -> BuildBlock? {
        let next = level(kind) + 1
        if builds.contains(where: { $0.kind == kind }) { return .building }
        if next > Balance.maxLevel { return .maxLevel }
        if kind == .queensChamber {
            let missing = Balance.chamberNeeds(forLevel: next).filter { level($0.key) < $0.value }
            if !missing.isEmpty { return .needs(missing) }
        } else if next > level(.queensChamber) {
            return .needsChamber(level: next)
        }
        if freeBuilderTeams == 0 { return .noFreeBuilders }
        let cost = Balance.cost(kind, toLevel: next)
        if honey < cost.honey { return .notEnoughHoney(short: cost.honey - honey) }
        return nil
    }

    /// Starts building or upgrading `kind`. Call `advance(to:)` first.
    @discardableResult
    mutating func startBuild(_ kind: StructureKind, now: Date) -> BuildBlock? {
        if let block = buildBlock(kind) { return block }
        let next = level(kind) + 1
        let cost = Balance.cost(kind, toLevel: next)
        honey -= cost.honey
        builds.append(Build(kind: kind, toLevel: next, startedAt: now, totalWork: cost.seconds, remainingWork: cost.seconds))
        return nil
    }

    /// Spends one royal jelly to finish a build at once.
    @discardableResult
    mutating func finishNow(_ buildID: UUID) -> Bool {
        guard royalJelly > 0, let i = builds.firstIndex(where: { $0.id == buildID }) else { return false }
        royalJelly -= 1
        let build = builds.remove(at: i)
        levels[build.kind] = build.toLevel
        tally.buildsFinished.append(build.kind)
        return true
    }

    // MARK: Tasks

    static let scoutNames = ["Juniper", "Clover", "Sage", "Poppy", "Linden", "Aster", "Tansy", "Bramble", "Yarrow", "Hazel"]

    /// Makes today's tasks from the repeating habits, once per day.
    mutating func prepareDay(now: Date, calendar: Calendar = .current) {
        let today = GameState.day(of: now, calendar: calendar)
        for habit in habits where !tasks.contains(where: { $0.habitID == habit.id && $0.day == today }) {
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
        case hiveAsleep
        case tooNew(until: Date)
        case tooSoon(until: Date)
    }

    /// Whether a self-reported task can be ticked right now, and if not, why.
    func tickBlock(_ task: TaskItem, now: Date, calendar: Calendar = .current) -> TickResult? {
        if task.isDone { return .alreadyDone }
        if task.day != GameState.day(of: now, calendar: calendar) { return .notToday }
        if task.confirm == .measured { return .needsMeasurement }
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

    /// Marks today's task for `measure` as done, because the phone confirmed it.
    /// Returns nil when there is no such open task today.
    @discardableResult
    mutating func confirmMeasured(_ measure: Measure, now: Date, tripMinutes: Int? = nil, calendar: Calendar = .current) -> ForagerTrip? {
        let today = GameState.day(of: now, calendar: calendar)
        guard let i = tasks.firstIndex(where: { $0.measure == measure && $0.day == today && !$0.isDone }) else { return nil }
        return complete(at: i, now: now, tripMinutes: tripMinutes, calendar: calendar)
    }

    private mutating func complete(at i: Int, now: Date, tripMinutes: Int?, calendar: Calendar) -> ForagerTrip {
        let today = GameState.day(of: now, calendar: calendar)
        var pay = Balance.nectar(for: tasks[i].confirm, plannedAhead: tasks[i].plannedAhead)
        if tasks[i].confirm == .selfReported {
            let doneToday = tasks.filter { $0.day == today && $0.isDone && $0.confirm == .selfReported }.count
            if doneToday >= Balance.selfReportedFullPayPerDay { pay = Balance.selfReportedOverLimitNectar }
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
        pay *= 1 + min(Balance.maxForagerBonus, Double(bees) * Balance.foragerBonusPerBee)
        pay = pay.rounded()
        tasks[i].completedAt = now
        tasks[i].nectarPaid = pay
        // Only something the user did on purpose keeps the streak; synced sleep does not.
        if tasks[i].confirm != .measured { markAction(now: now, calendar: calendar) }
        return sendForagers(nectar: pay, title: tasks[i].title, now: now, tripMinutes: tripMinutes)
    }

    private mutating func sendForagers(nectar: Double, title: String, now: Date, tripMinutes: Int?) -> ForagerTrip {
        let minutes = tripMinutes ?? Int.random(in: Balance.tripMinutes)
        let scout = GameState.scoutNames[(trips.count + tasks.filter(\.isDone).count) % GameState.scoutNames.count]
        let trip = ForagerTrip(scout: scout, nectar: nectar, leftAt: now,
                               returnsAt: now.addingTimeInterval(Double(minutes) * 60), taskTitle: title)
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
        if Balance.streakMilestones.contains(streak.count), !streak.milestonesPaid.contains(streak.count) {
            streak.milestonesPaid.append(streak.count)
            royalJelly += Balance.royalJellyPerMilestone
        }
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
        journal.append(JournalEntry(day: today, wentWell: wentWell, gotInTheWay: gotInTheWay, sealedAt: now))
        markAction(now: now, calendar: calendar)
        var pay = Balance.nectar(for: .proven, plannedAhead: false)
        pay = (pay * (1 + min(Balance.maxForagerBonus, Double(bees) * Balance.foragerBonusPerBee))).rounded()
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
        let report = MorningReport(day: today, vigor: vigor ?? Vigor(level: .resting, day: today, score: 0),
                                   sleep: night, tally: isFirstDay ? Tally() : tally,
                                   nightShiftKept: keptNightShift, streak: streak.count, isFirstDay: isFirstDay)
        tally = Tally()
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
        let score = VigorScore.score(sleep, targets: targets, calendar: calendar)
        var level = VigorScore.level(score: score, source: sleep.source)
        let runBefore = first ? thrivingRun : max(0, thrivingRun - ((vigor?.level ?? .resting) >= .thriving ? 1 : 0))
        if level >= .thriving, runBefore + 1 >= 3 { level = .peak }
        if !first, let current = vigor, current.level >= level, current.score >= score { return }
        thrivingRun = level >= .thriving ? runBefore + 1 : 0
        vigor = Vigor(level: level, day: today, score: score)
        if sleep.asleepSeconds >= targets.goalHours * 3600 * 0.98 {
            confirmMeasured(.sleepGoal, now: now, calendar: calendar)
        }
    }
}
