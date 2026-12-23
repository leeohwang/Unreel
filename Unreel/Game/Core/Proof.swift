import Foundation

// Proven tasks (the focus timer and photo proof), skipping a habit for a day, and
// the Journal Comb's collection. Everything saved here hangs off `GameState.records`
// and optional fields, so hives saved before this file existed still load.

/// How a proven task is proven.
enum ProofKind: String, Codable, CaseIterable {
    /// A timer the user sits through, with their distracting apps locked for its length.
    case focus
    /// A photo taken with the camera at that moment and kept on the phone.
    case photo
}

/// What a proven task asks for, and once it is done, what was handed in.
struct ProofPlan: Codable, Equatable {
    var kind: ProofKind
    /// How long the focus timer runs.
    var focusMinutes: Int?
    /// The file name of the photo, once taken. The picture itself is kept by the app, outside the save.
    var photo: String?

    static func focus(minutes: Int) -> ProofPlan {
        ProofPlan(kind: .focus, focusMinutes: max(Balance.focusMinMinutes, minutes))
    }
    static let photo = ProofPlan(kind: .photo)
}

/// A focus timer that is running, or has run out and is waiting to be collected.
struct FocusSession: Codable, Equatable {
    var taskID: UUID
    var startedAt: Date
    var endsAt: Date
    /// True when Screen Time holds the user's chosen apps shut for the session, so
    /// leaving Nectar is fine. Otherwise Nectar has to stay on screen.
    var locked: Bool
    /// When Nectar was last left (without the lock), and the time spent away before that.
    var awaySince: Date?
    var awaySeconds: TimeInterval = 0
}

/// One day a habit was skipped.
struct HabitSkip: Codable, Equatable {
    var habitID: UUID
    var day: String
    /// What the habit's `lastDoneDay` was before the skip carried its run over, to undo it.
    var lastDoneBefore: String?
    var carriedRun = false
    /// The task as it was, so bringing it back changes neither its pay nor its wait.
    var task: TaskItem?
}

/// A full month of the Journal Comb, kept as a frame.
struct CombFrame: Codable, Equatable, Identifiable {
    /// "2026-12".
    var month: String
    var earnedAt: Date
    var royalJelly: Int
    /// False until the Journal has shown it.
    var seen = false

    var id: String { month }
}

enum Season: String, Codable, CaseIterable {
    case winter, spring, summer, autumn

    /// The season a month ("2026-12") falls in, north of the equator.
    static func of(month: String) -> Season {
        switch Int(month.suffix(2)) ?? 1 {
        case 3...5: return .spring
        case 6...8: return .summer
        case 9...11: return .autumn
        default: return .winter
        }
    }
}

/// A task as it stood at the end of its day. Tasks themselves are cleared after a month; these stay.
struct TaskNote: Codable, Equatable {
    var title: String
    var done: Bool
    var confirm: Confirmation
    var proof: ProofKind?
    var nectar: Double
}

/// What the Journal Comb shows for a day besides the entry: vigor, sleep and tasks.
struct DayRecord: Codable, Equatable {
    var day: String
    var vigor: VigorLevel?
    var vigorScore: Int?
    var asleepSeconds: TimeInterval?
    var sleepSource: SleepSummary.Source?
    var tasks: [TaskNote]?
}

/// Everything this file saves, in one optional field of `GameState`.
struct HiveRecords: Codable, Equatable {
    var focus: FocusSession?
    var skips: [HabitSkip]?
    var frames: [CombFrame]?
    var days: [DayRecord]?
}

extension Balance {
    static let focusMinuteChoices = [15, 25, 45, 60, 90]
    static let focusMinMinutes = 10
    /// Without the lock, Nectar may be off screen for this long in total before a focus session is lost.
    static let focusAwayAllowance: TimeInterval = 60
    /// A month counts as full only if the hive existed for at least this many of its days.
    static let combFrameMinDays = 14
    static let combFrameRoyalJelly = 2
}

extension GameState {

    // MARK: Proven tasks

    /// What a task asks for as proof (habit-made tasks take it from their habit), or nil if it isn't a proven task.
    func proof(of task: TaskItem) -> ProofPlan? {
        guard task.confirm == .proven else { return nil }
        if let plan = task.proof { return plan }
        return task.habitID.flatMap { id in habits.first { $0.id == id }?.proof }
    }

    /// Adds a task that is confirmed by a focus timer or a photo, and so pays double.
    @discardableResult
    mutating func addProvenTask(title: String, proof: ProofPlan, forTomorrow: Bool = false, repeats: Bool = false,
                                now: Date, calendar: Calendar = .current) -> TaskItem {
        var plan = proof
        plan.photo = nil
        if plan.kind == .focus { plan.focusMinutes = max(Balance.focusMinMinutes, plan.focusMinutes ?? 25) }
        let made = addTask(title: title, forTomorrow: forTomorrow, repeats: repeats, now: now, calendar: calendar)
        guard let i = tasks.firstIndex(where: { $0.id == made.id }) else { return made }
        tasks[i].confirm = .proven
        tasks[i].proof = plan
        if let habitID = made.habitID, let h = habits.firstIndex(where: { $0.id == habitID }) {
            habits[h].confirm = .proven
            habits[h].proof = plan
        }
        return tasks[i]
    }

    enum ProofBlock: Equatable {
        case alreadyDone
        case notToday
        /// Not a task that takes this kind of proof.
        case wrongKind
        case hiveAsleep
        /// A photo can't be handed in the moment its task is written.
        case tooNew(until: Date)
        /// Another focus timer is running.
        case focusRunning
    }

    /// Why a proven task can't be started or handed in right now, or nil if it can.
    func proofBlock(_ task: TaskItem, now: Date, calendar: Calendar = .current) -> ProofBlock? {
        if task.isDone { return .alreadyDone }
        guard let plan = proof(of: task) else { return .wrongKind }
        if task.day != GameState.day(of: now, calendar: calendar) { return .notToday }
        if isAsleep(at: now, calendar: calendar) { return .hiveAsleep }
        switch plan.kind {
        case .focus:
            // The timer itself is the wait.
            if let running = records?.focus, running.taskID != task.id { return .focusRunning }
        case .photo:
            let ready = task.createdAt.addingTimeInterval(Balance.minAgeBeforeTick)
            if !task.plannedAhead, now < ready { return .tooNew(until: ready) }
        }
        return nil
    }

    // MARK: Focus timer

    var focus: FocusSession? { records?.focus }

    /// Starts the focus timer for a task. `locked` says whether Screen Time is holding the
    /// user's apps shut for its length; without it, Nectar has to stay on screen.
    @discardableResult
    mutating func startFocus(_ id: UUID, locked: Bool, now: Date, calendar: Calendar = .current) -> ProofBlock? {
        guard let task = tasks.first(where: { $0.id == id }) else { return .wrongKind }
        guard let plan = proof(of: task), plan.kind == .focus else { return .wrongKind }
        if records?.focus != nil { return .focusRunning }
        if let block = proofBlock(task, now: now, calendar: calendar) { return block }
        let minutes = max(Balance.focusMinMinutes, plan.focusMinutes ?? 25)
        var r = records ?? HiveRecords()
        r.focus = FocusSession(taskID: id, startedAt: now, endsAt: now.addingTimeInterval(Double(minutes) * 60), locked: locked)
        records = r
        return nil
    }

    /// Nectar went off screen during a session.
    mutating func focusLeftApp(now: Date) {
        guard var s = records?.focus, s.awaySince == nil, now < s.endsAt else { return }
        s.awaySince = now
        records?.focus = s
    }

    /// Nectar is back on screen.
    mutating func focusCameBack(now: Date) {
        guard var s = records?.focus, let since = s.awaySince else { return }
        s.awaySeconds += max(0, min(now, s.endsAt).timeIntervalSince(since))
        s.awaySince = nil
        records?.focus = s
    }

    enum FocusStatus: Equatable {
        case none
        case running(until: Date)
        /// Time is up and the nectar can be collected.
        case finished
        /// Nectar was away too long, or the lock came off.
        case broken
    }

    /// `lockHeld` is whether the session's Screen Time lock is still on (ignored for sessions without one).
    func focusStatus(now: Date, lockHeld: Bool = true) -> FocusStatus {
        guard let s = records?.focus else { return .none }
        if s.locked {
            if !lockHeld { return .broken }
        } else {
            let away = s.awaySeconds + (s.awaySince.map { max(0, min(now, s.endsAt).timeIntervalSince($0)) } ?? 0)
            if away > Balance.focusAwayAllowance { return .broken }
        }
        return now >= s.endsAt ? .finished : .running(until: s.endsAt)
    }

    enum FocusResult: Equatable {
        case sent(ForagerTrip)
        case notYet(until: Date)
        case broken
        case none
    }

    /// Collects a finished session: the task is done as of the moment the timer ran out,
    /// so coming back late costs nothing. A broken session is cleared without pay.
    @discardableResult
    mutating func finishFocus(now: Date, lockHeld: Bool = true, tripMinutes: Int? = nil, calendar: Calendar = .current) -> FocusResult {
        guard let s = records?.focus else { return .none }
        switch focusStatus(now: now, lockHeld: lockHeld) {
        case .none: return .none
        case .running(let until): return .notYet(until: until)
        case .broken:
            records?.focus = nil
            return .broken
        case .finished:
            records?.focus = nil
            guard let i = tasks.firstIndex(where: { $0.id == s.taskID }), !tasks[i].isDone else { return .none }
            if tasks[i].proof == nil { tasks[i].proof = proof(of: tasks[i]) }
            return .sent(complete(at: i, now: s.endsAt, tripMinutes: tripMinutes, calendar: calendar))
        }
    }

    /// Gives up the running session. Nothing is paid and the task stays open.
    mutating func cancelFocus() { records?.focus = nil }

    // MARK: Photo proof

    enum PhotoResult: Equatable {
        case sent(ForagerTrip)
        case blocked(ProofBlock)
    }

    /// Hands in a photo for a task. `file` is the name the app saved the picture under.
    @discardableResult
    mutating func provePhoto(_ id: UUID, file: String, now: Date, tripMinutes: Int? = nil, calendar: Calendar = .current) -> PhotoResult {
        guard let i = tasks.firstIndex(where: { $0.id == id }) else { return .blocked(.wrongKind) }
        guard var plan = proof(of: tasks[i]), plan.kind == .photo else { return .blocked(.wrongKind) }
        if let block = proofBlock(tasks[i], now: now, calendar: calendar) { return .blocked(block) }
        plan.photo = file
        tasks[i].proof = plan
        return .sent(complete(at: i, now: now, tripMinutes: tripMinutes, calendar: calendar))
    }

    /// The photo files the save still points at. The app deletes any others.
    var photosInUse: Set<String> { Set(tasks.compactMap { $0.proof?.photo }) }

    // MARK: Skipping a habit for a day

    func isSkipped(_ habitID: UUID, on day: String) -> Bool {
        (records?.skips ?? []).contains { $0.habitID == habitID && $0.day == day }
    }

    /// The habits skipped on a day, for the "bring back" list.
    func skippedHabits(on day: String) -> [Habit] {
        let ids = Set((records?.skips ?? []).filter { $0.day == day }.map(\.habitID))
        return habits.filter { ids.contains($0.id) }
    }

    /// Takes today's task of a habit off the list for today only. The habit comes back
    /// tomorrow, and a run of days in a row is carried over the gap (the skipped day
    /// doesn't count toward the week, and doesn't break it). False if it can't be skipped.
    @discardableResult
    mutating func skipHabit(taskID: UUID, now: Date, calendar: Calendar = .current) -> Bool {
        let today = GameState.day(of: now, calendar: calendar)
        guard let task = tasks.first(where: { $0.id == taskID }), !task.isDone, task.day == today,
              let habitID = task.habitID, let h = habits.firstIndex(where: { $0.id == habitID }),
              !isSkipped(habitID, on: today), records?.focus?.taskID != taskID else { return false }
        var skip = HabitSkip(habitID: habitID, day: today, lastDoneBefore: habits[h].lastDoneDay)
        skip.task = task
        if let last = habits[h].lastDoneDay, GameState.days(from: last, to: today, calendar: calendar) == 1 {
            habits[h].lastDoneDay = today
            skip.carriedRun = true
        }
        var r = records ?? HiveRecords()
        r.skips = (r.skips ?? []).filter { GameState.days(from: $0.day, to: today, calendar: calendar) <= 31 } + [skip]
        records = r
        tasks.removeAll { $0.id == taskID }
        return true
    }

    /// Undoes today's skip: the task is back on today's list.
    mutating func unskipHabit(_ habitID: UUID, now: Date, calendar: Calendar = .current) {
        let today = GameState.day(of: now, calendar: calendar)
        guard let skip = records?.skips?.first(where: { $0.habitID == habitID && $0.day == today }) else { return }
        records?.skips?.removeAll { $0.habitID == habitID && $0.day == today }
        if skip.carriedRun, let h = habits.firstIndex(where: { $0.id == habitID }), habits[h].lastDoneDay == today {
            habits[h].lastDoneDay = skip.lastDoneBefore
        }
        if let task = skip.task, habits.contains(where: { $0.id == habitID }),
           !tasks.contains(where: { $0.habitID == habitID && $0.day == today }) {
            tasks.append(task)
        }
        prepareDay(now: now, calendar: calendar)
    }

    // MARK: Journal Comb collection

    /// The day strings of a month ("2026-12"), first to last.
    static func days(inMonth month: String, calendar: Calendar = .current) -> [String] {
        let p = month.split(separator: "-").compactMap { Int($0) }
        guard p.count == 2, let first = calendar.date(from: DateComponents(year: p[0], month: p[1], day: 1, hour: 12)),
              let count = calendar.range(of: .day, in: .month, for: first)?.count else { return [] }
        return (1...count).map { String(format: "%04d-%02d-%02d", p[0], p[1], $0) }
    }

    struct CombProgress: Equatable {
        /// Sealed cells among the days that count.
        var sealed: Int
        /// The days that count: the whole month, or from the hive's first day if it began mid-month.
        var needed: Int
        /// Whether a frame can be earned at all (a hive that began late in the month can't fill it).
        var canEarn: Bool
        var isFull: Bool { canEarn && sealed >= needed }
    }

    func combProgress(month: String, calendar: Calendar = .current) -> CombProgress {
        let firstDay = GameState.day(of: createdAt, calendar: calendar)
        let counted = GameState.days(inMonth: month, calendar: calendar).filter { $0 >= firstDay }
        let sealed = Set(journal.map(\.day))
        return CombProgress(sealed: counted.filter { sealed.contains($0) }.count, needed: counted.count,
                            canEarn: counted.count >= Balance.combFrameMinDays)
    }

    var combFrames: [CombFrame] { (records?.frames ?? []).sorted { $0.month < $1.month } }

    /// Gives a frame and a little royal jelly for every month whose comb is full and
    /// hasn't been rewarded yet. Returns the new frames.
    @discardableResult
    mutating func awardCombFrames(now: Date, calendar: Calendar = .current) -> [CombFrame] {
        let have = Set((records?.frames ?? []).map(\.month))
        let months = Set(journal.map { String($0.day.prefix(7)) }).subtracting(have).sorted()
        var new: [CombFrame] = []
        for month in months where combProgress(month: month, calendar: calendar).isFull {
            new.append(CombFrame(month: month, earnedAt: now, royalJelly: Balance.combFrameRoyalJelly))
            royalJelly += Balance.combFrameRoyalJelly
        }
        guard !new.isEmpty else { return [] }
        var r = records ?? HiveRecords()
        r.frames = (r.frames ?? []) + new
        records = r
        return new
    }

    mutating func markCombFramesSeen() {
        guard var frames = records?.frames, frames.contains(where: { !$0.seen }) else { return }
        for i in frames.indices { frames[i].seen = true }
        records?.frames = frames
    }

    // MARK: Day records

    func dayRecord(on day: String) -> DayRecord? { records?.days?.first { $0.day == day } }

    private mutating func editRecord(_ day: String, _ change: (inout DayRecord) -> Void) {
        var r = records ?? HiveRecords()
        var days = r.days ?? []
        if let i = days.firstIndex(where: { $0.day == day }) {
            change(&days[i])
        } else {
            var record = DayRecord(day: day)
            change(&record)
            days.append(record)
        }
        r.days = days
        records = r
    }

    /// Remembers the night that led into the game day of `now`, for the comb.
    mutating func noteNight(_ sleep: SleepSummary?, now: Date, calendar: Calendar = .current) {
        guard let sleep else { return }
        editRecord(GameState.day(of: now, calendar: calendar)) {
            $0.asleepSeconds = sleep.asleepSeconds
            $0.sleepSource = sleep.source
        }
    }

    /// Keeps the comb's records up to date: today's vigor, and the task list of days that
    /// are over (tasks themselves are cleared after a month). Cheap, and safe to call often.
    mutating func keepRecords(now: Date, calendar: Calendar = .current) {
        let today = GameState.day(of: now, calendar: calendar)
        if let v = vigor, v.day == today {
            let known = dayRecord(on: today)
            if known?.vigor != v.level || known?.vigorScore != v.score {
                editRecord(today) { $0.vigor = v.level; $0.vigorScore = v.score }
            }
        }
        let noted = Set((records?.days ?? []).filter { $0.tasks != nil }.map(\.day))
        let over = Set(tasks.map(\.day)).filter { $0 < today && !noted.contains($0) }
        for day in over {
            let notes = tasks(on: day).map {
                TaskNote(title: $0.title, done: $0.isDone, confirm: $0.confirm, proof: proof(of: $0)?.kind, nectar: $0.nectarPaid)
            }
            editRecord(day) { $0.tasks = notes }
        }
    }
}
