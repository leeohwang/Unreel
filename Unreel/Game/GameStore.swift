import Foundation
import SwiftUI

/// The live game: holds the saved `GameState`, moves it forward in time, and
/// saves it after every change. All screens read `state` and change it through here.
///
/// The rules themselves are in Game/Core (plain Foundation, tested with `swift test`).
@MainActor
final class GameStore: ObservableObject {
    static let shared = GameStore()

    @Published private(set) var state: GameState
    /// Set when a new day's morning report is ready; the shell shows it and clears it.
    @Published var report: MorningReport?
    /// Set after a few hours away, when there is no morning report: what happened meanwhile.
    /// The shell shows it; `closeNews()` clears it.
    @Published private(set) var away: AwayNews?
    /// The same while it isn't settled yet whether the morning report takes its place.
    @Published private var awayPending: AwayNews?
    /// How many of `events` the welcome back has told already, so they need no message of their own.
    private(set) var toldEvents = 0
    /// Calls of `appBecameActive()` that are still running.
    private var openings = 0
    /// The latest things that happened (builds done, foragers back), newest last.
    /// Screens may show them and call `clearEvents()`.
    @Published private(set) var events: [GameEvent] = []

    private let fileURL: URL

    init(fileURL: URL = GameStore.defaultURL) {
        self.fileURL = fileURL
        if let data = try? Data(contentsOf: fileURL),
           let saved = try? JSONDecoder().decode(GameState.self, from: data) {
            state = saved
            // Hives saved before chambers had places get their comb here.
            state.migrate()
        } else {
            state = GameState(now: Date())
        }
    }

    /// In Application Support, which is part of the phone's own iCloud or computer backup.
    nonisolated static var defaultURL: URL {
        let dir = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir.appendingPathComponent("hive.json")
    }

    // MARK: Time

    /// Brings the hive up to now. Call when the app opens and about once a second while a game screen shows.
    func refresh(now: Date = Date()) {
        let before = state
        let new = state.advance(to: now, lockOnSince: LockStore.lockedSince)
        if let news = state.awayNews(since: before, events: new, now: now) { awayPending = news }
        // The hive only counts as left alone while nobody has it open (Winter.swift).
        state.noteOpened(now: now)
        state.prepareDay(now: now)
        state.keepRecords(now: now)
        if !new.isEmpty { events.append(contentsOf: new) }
        if events.count > 20 { events.removeFirst(events.count - 20) }
        // Saving every second would be wasteful: save when something countable changed.
        if !new.isEmpty || state.tasks != before.tasks || state.records != before.records || state.isWintering != before.isWintering
            || state.season != before.season || now.timeIntervalSince(lastSave) > 60 { save() }
        if state.isWintering != before.isWintering { GameAlerts.sync(state.plannedAlerts(now: now)) }
        if !new.isEmpty { GameAlerts.sync(state.plannedAlerts(now: now)) }
    }

    func clearEvents() {
        events.removeAll()
        toldEvents = 0
    }

    /// Runs one change to the game: brings the hive up to now, applies `body`, saves,
    /// and reschedules notifications. Every screen action goes through here.
    @discardableResult
    func act<T>(now: Date = Date(), _ body: (inout GameState, Date) -> T) -> T {
        refresh(now: now)
        let result = body(&state, now)
        save()
        GameAlerts.sync(state.plannedAlerts(now: now))
        return result
    }

    // MARK: The actions screens use

    /// Sets a new structure down and starts building it. Nil means it worked.
    @discardableResult
    func place(_ kind: StructureKind, at: Hex, variant: Int? = nil) -> GameState.BuildBlock? {
        act { $0.place(kind, at: at, variant: variant, now: $1, work: self.introWork) }
    }

    @discardableResult
    func upgrade(_ structure: Structure) -> GameState.BuildBlock? {
        act { $0.upgrade(structure.id, now: $1, work: self.introWork) }
    }

    /// Moves a structure to another spot. Free. False if it doesn't fit there.
    @discardableResult
    func move(_ structure: Structure, to: Hex) -> Bool { act { s, _ in s.move(structure.id, to: to) } }

    /// Takes a wall piece or decoration away.
    @discardableResult
    func remove(_ structure: Structure) -> Bool { act { s, _ in s.remove(structure.id) } }

    /// Sends builders to clear a twig, pebble or leaf.
    @discardableResult
    func clear(_ obstacle: Obstacle) -> GameState.BuildBlock? { act { s, _ in s.clear(obstacle.id) } }

    @discardableResult
    func repair(_ ruin: Obstacle) -> GameState.BuildBlock? { act { $0.repair(ruin.id, now: $1) } }

    /// Carries what waits in a chamber to the stores. Returns how much was moved.
    @discardableResult
    func collect(_ what: Harvest) -> Double { act { s, _ in s.collect(what) } }

    /// Finishes a build at once for one royal jelly (`free` is for the intro).
    @discardableResult
    func finishNow(_ build: Build, free: Bool = false) -> Bool {
        let done = act { s, _ in s.finishNow(build.id, free: free) }
        if done { events.append(.buildFinished(build.kind, level: build.toLevel)) }
        return done
    }

    // MARK: The intro

    /// While the intro runs, builds take a few seconds.
    private var introWork: TimeInterval? { state.introDone ? nil : introBuildSeconds }
    static let usualIntroBuildSeconds: TimeInterval = 6
    /// The intro makes its first build a little longer, so "Finish now" has something to do.
    var introBuildSeconds = GameStore.usualIntroBuildSeconds

    var introStep: Int { state.intro?.step ?? 0 }

    /// Saves where the intro is, so closing the app resumes at the same step.
    func setIntroStep(_ step: Int) { act { s, _ in s.setIntro(step: step) } }

    /// Keeps honey from running out during the intro.
    func introTopUp(honey: Double) { act { s, _ in s.introTopUp(honey: honey) } }

    /// The intro's first tick: no waiting, and the foragers are back in a few seconds.
    @discardableResult
    func introTick(_ task: TaskItem, tripSeconds: TimeInterval = 10) -> ForagerTrip? {
        act { $0.introTick(task.id, now: $1, tripSeconds: tripSeconds) }
    }

    func setHiveName(_ name: String) {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        act { s, _ in s.hiveName = trimmed.isEmpty ? nil : String(trimmed.prefix(24)) }
    }

    /// Ends the intro and wakes the hive for its first day. The intro itself was the
    /// welcome, so the first-day report is not shown on top of it.
    func finishIntro() async {
        act { s, now in
            s.setIntro(step: 0, done: true)
            // From tomorrow on, each day brings one new thing (FirstWeek.swift).
            s.beginFirstWeek(now: now)
        }
        await appBecameActive()
    }

    @discardableResult
    func addTask(_ title: String, forTomorrow: Bool = false, repeats: Bool = false, measure: Measure? = nil) -> TaskItem {
        act { $0.addTask(title: title, forTomorrow: forTomorrow, repeats: repeats, measure: measure, now: $1) }
    }

    func removeTask(_ task: TaskItem, stopRepeating: Bool = false) {
        act { s, _ in s.removeTask(task.id, stopRepeating: stopRepeating) }
    }

    func carryOver(_ task: TaskItem) { act { $0.carryOver(task.id, now: $1) } }

    @discardableResult
    func tick(_ task: TaskItem) -> GameState.TickResult { act { $0.tick(task.id, now: $1) } }

    /// Seals today's journal entry (pays once a day; later calls just update the text).
    @discardableResult
    func sealJournal(wentWell: String, gotInTheWay: String) -> ForagerTrip? {
        act {
            let trip = $0.sealJournal(wentWell: wentWell, gotInTheWay: gotInTheWay, now: $1)
            // A month with every cell sealed earns its comb frame.
            $0.awardCombFrames(now: $1)
            return trip
        }
    }

    /// Returns whether bedtime was on time (the night shift started).
    @discardableResult
    func putToBed() -> Bool { act { $0.putToBed(now: $1) } }

    /// Takes the unread dot off these field guide entries.
    func markGuideRead(_ ids: [String]) {
        guard !ids.isEmpty else { return }
        act { s, _ in s.markGuideRead(ids) }
    }

    func setTargets(_ targets: SleepTargets) { act { s, _ in s.targets = targets } }

    // MARK: Today

    var today: String { GameState.day(of: Date()) }
    var todaysTasks: [TaskItem] { state.tasks(on: today) }
    var tomorrow: String { GameState.day(of: GameState.dayEnd(of: Date()).addingTimeInterval(60)) }
    var isAsleep: Bool { state.isAsleep(at: Date()) }

    // MARK: Morning

    /// When the app opens: wakes the hive if a new day has started (reading last
    /// night's sleep from Apple Health when allowed) and checks the things the phone can confirm.
    func appBecameActive() async {
        openings += 1
        defer {
            openings -= 1
            settleAwayNews()
        }
        refresh()
        // The morning report waits until the intro is over, and until a wintering hive is woken.
        guard state.introDone, !state.isWintering else { return }
        noteHemisphere()
        let now = Date()
        let sleep = await HealthData.lastNight(now: now)
        if state.morningReportDue(now: now) {
            let new = act(now: now) { s, t -> MorningReport? in
                let report = s.wake(now: t, sleep: sleep)
                // The Journal Comb remembers each day's sleep.
                s.noteNight(report?.sleep, now: t)
                return report
            }
            ProofPhotos.prune(keeping: state.photosInUse)
            // A hive that had the intro was already welcomed (`intro` is nil in older saves).
            report = new?.isFirstDay == true && state.intro != nil ? nil : new
        } else if let sleep {
            // Sleep that synced after the report can still raise today's vigor.
            act(now: now) { $0.setVigor(from: sleep, now: $1); $0.noteNight(sleep, now: $1) }
        }
        await confirmMeasuredTasks(now: now)
    }

    // MARK: News on coming back

    /// The morning report or the welcome back shows, or is about to. Everything else that
    /// opens by itself waits for this to be false.
    var hasNews: Bool { report != nil || away != nil || awayPending != nil }

    /// Coming back from hours in Instagram, inside the app, is a return to the hive too.
    /// Call it after `refresh()` while the game shows.
    func openNewsIfWaiting() {
        guard awayPending != nil, openings == 0 else { return }
        Task { await appBecameActive() }
    }

    /// Shows the welcome back, unless the morning report has the floor or nothing happened.
    private func settleAwayNews() {
        guard let news = awayPending else { return }
        awayPending = nil
        // The morning report counts all of this too.
        if report != nil { toldEvents = events.count }
        guard report == nil, !state.isWintering, state.focus == nil,
              !news.isEmpty || state.raidToShow != nil || state.goalToShow != nil else { return }
        away = news
        toldEvents = events.count
    }

    /// Closes the morning report or the welcome back. Both have told of a raid and of a met
    /// goal, so those don't open screens of their own, unless the player wants to watch the raid.
    func closeNews(watchingRaid: Bool = false) {
        if state.goalToShow != nil { markGoalSeen() }
        if !watchingRaid, state.raidToShow != nil { markRaidSeen() }
        away = nil
        report = nil
    }

    /// Checks right away whether the phone can already confirm a measured task (after adding one).
    func checkMeasuredTasks() async {
        let now = Date()
        if let sleep = await HealthData.lastNight(now: now) { act(now: now) { $0.setVigor(from: sleep, now: $1) } }
        await confirmMeasuredTasks(now: now)
    }

    /// Confirms today's measured tasks the phone can vouch for.
    private func confirmMeasuredTasks(now: Date) async {
        let open = Set(todaysTasks.filter { !$0.isDone }.compactMap(\.measure))
        if open.contains(.steps), await HealthData.stepsToday(now: now) >= state.targets.stepGoal {
            act(now: now) { s, t in _ = s.confirmMeasured(.steps, now: t) }
        }
        if open.contains(.workout), await HealthData.workedOutToday(now: now) {
            act(now: now) { s, t in _ = s.confirmMeasured(.workout, now: t) }
        }
        // "Locked all day" is confirmed in the evening, once the lock has been on since the day began.
        if open.contains(.lockOn), let since = LockStore.lockedSince {
            let dayStart = GameState.dayEnd(of: now).addingTimeInterval(-86400)
            let evening = state.bedtime(forDayOf: now).addingTimeInterval(-3 * 3600)
            if since <= dayStart.addingTimeInterval(3 * 3600), now >= evening {
                act(now: now) { s, t in _ = s.confirmMeasured(.lockOn, now: t) }
            }
        }
    }

    // MARK: Saving

    private var lastSave = Date.distantPast

    func save() {
        lastSave = Date()
        guard let data = try? JSONEncoder().encode(state) else { return }
        try? data.write(to: fileURL, options: .atomic)
    }

    #if DEBUG
    /// Debug builds only: skip ahead to see timers finish.
    func debugSkip(hours: Double) {
        state.clock = state.clock.addingTimeInterval(-hours * 3600)
        for i in state.trips.indices { state.trips[i].returnsAt.addTimeInterval(-hours * 3600) }
        refresh()
        save()
    }

    /// Moves everything the hive remembers back in time, so the time in between passes at once.
    func debugRewind(seconds: TimeInterval) {
        state.clock = state.clock.addingTimeInterval(-seconds)
        state.winter?.lastOpened?.addTimeInterval(-seconds)
        state.winter?.cluster?.since.addTimeInterval(-seconds)
        for i in state.trips.indices { state.trips[i].returnsAt.addTimeInterval(-seconds) }
        refresh()
        save()
    }

    func debugReset() {
        state = GameState(now: Date())
        report = nil
        away = nil
        awayPending = nil
        save()
    }
    #endif
}
