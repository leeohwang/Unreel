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
    /// The latest things that happened (builds done, foragers back), newest last.
    /// Screens may show them and call `clearEvents()`.
    @Published private(set) var events: [GameEvent] = []

    private let fileURL: URL

    init(fileURL: URL = GameStore.defaultURL) {
        self.fileURL = fileURL
        if let data = try? Data(contentsOf: fileURL),
           let saved = try? JSONDecoder().decode(GameState.self, from: data) {
            state = saved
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
        state.prepareDay(now: now)
        if !new.isEmpty { events.append(contentsOf: new) }
        if events.count > 20 { events.removeFirst(events.count - 20) }
        // Saving every second would be wasteful: save when something countable changed.
        if !new.isEmpty || state.tasks != before.tasks || now.timeIntervalSince(lastSave) > 60 { save() }
        if !new.isEmpty { GameAlerts.sync(state.plannedAlerts(now: now)) }
    }

    func clearEvents() { events.removeAll() }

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

    @discardableResult
    func startBuild(_ kind: StructureKind) -> GameState.BuildBlock? { act { $0.startBuild(kind, now: $1) } }

    @discardableResult
    func finishNow(_ build: Build) -> Bool {
        let done = act { s, _ in s.finishNow(build.id) }
        if done { events.append(.buildFinished(build.kind, level: build.toLevel)) }
        return done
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
        act { $0.sealJournal(wentWell: wentWell, gotInTheWay: gotInTheWay, now: $1) }
    }

    /// Returns whether bedtime was on time (the night shift started).
    @discardableResult
    func putToBed() -> Bool { act { $0.putToBed(now: $1) } }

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
        refresh()
        let now = Date()
        let sleep = await HealthData.lastNight(now: now)
        if state.morningReportDue(now: now) {
            report = act(now: now) { $0.wake(now: $1, sleep: sleep) }
        } else if let sleep {
            // Sleep that synced after the report can still raise today's vigor.
            act(now: now) { $0.setVigor(from: sleep, now: $1) }
        }
        await confirmMeasuredTasks(now: now)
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

    func debugReset() {
        state = GameState(now: Date())
        report = nil
        save()
    }
    #endif
}
