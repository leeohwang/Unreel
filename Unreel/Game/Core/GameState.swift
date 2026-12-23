import Foundation

/// The six structures of the core loop.
enum StructureKind: String, Codable, CaseIterable, Hashable {
    case queensChamber, broodNursery, nectarCells, ripeningGallery, honeyStores, waxWorks

    var name: String {
        switch self {
        case .queensChamber: return "Queen's Chamber"
        case .broodNursery: return "Brood Nursery"
        case .nectarCells: return "Nectar Cells"
        case .ripeningGallery: return "Ripening Gallery"
        case .honeyStores: return "Honey Stores"
        case .waxWorks: return "Wax Works"
        }
    }

    var blurb: String {
        switch self {
        case .queensChamber: return "The heart of the hive. Its level unlocks everything else."
        case .broodNursery: return "Nurse bees turn pollen into new bees here."
        case .nectarCells: return "Holds the nectar your foragers bring home."
        case .ripeningGallery: return "Receiver bees fan nectar down into honey."
        case .honeyStores: return "Capped honey. It pays for building and protects your streak."
        case .waxWorks: return "Home of the builders. Each level adds a builder team."
        }
    }
}

/// How a task is confirmed, which sets its pay (1x, 2x, 3x).
enum Confirmation: String, Codable {
    /// The user ticks it off.
    case selfReported
    /// Done inside the app (the evening journal).
    case proven
    /// The phone records it (Apple Health, the Instagram lock).
    case measured
}

/// The things the phone can confirm on its own.
enum Measure: String, Codable, CaseIterable {
    case sleepGoal, bedtimeKept, lockOn, steps, workout

    var title: String {
        switch self {
        case .sleepGoal: return "Hit your sleep goal"
        case .bedtimeKept: return "Hive in bed on time"
        case .lockOn: return "Keep Instagram locked all day"
        case .steps: return "Reach your step goal"
        case .workout: return "Do a workout"
        }
    }
}

struct TaskItem: Codable, Identifiable, Equatable {
    var id = UUID()
    var title: String
    var confirm: Confirmation = .selfReported
    var measure: Measure?
    /// The game day ("2026-12-23") this task belongs to.
    var day: String
    var createdAt: Date
    /// Written in the evening journal for the next day (pays the planning bonus).
    var plannedAhead = false
    /// Set when this task was made from a repeating habit.
    var habitID: UUID?
    var completedAt: Date?
    var nectarPaid: Double = 0

    var isDone: Bool { completedAt != nil }
}

/// A repeating task. One `TaskItem` is made from it each day.
struct Habit: Codable, Identifiable, Equatable {
    var id = UUID()
    var title: String
    var confirm: Confirmation = .selfReported
    var measure: Measure?
    /// Days in a row it was completed.
    var run = 0
    var lastDoneDay: String?
}

/// Foragers out after a ticked task. Their nectar lands when they return.
struct ForagerTrip: Codable, Identifiable, Equatable {
    var id = UUID()
    var scout: String
    var nectar: Double
    var leftAt: Date
    var returnsAt: Date
    var taskTitle: String
}

struct Build: Codable, Identifiable, Equatable {
    var id = UUID()
    var kind: StructureKind
    var toLevel: Int
    var startedAt: Date
    /// Seconds of builder work in total and still to do. Vigor and the night
    /// shift make work go faster than the clock.
    var totalWork: TimeInterval
    var remainingWork: TimeInterval
}

enum VigorLevel: Int, Codable, Comparable, CaseIterable {
    case resting, steady, thriving, peak

    static func < (a: VigorLevel, b: VigorLevel) -> Bool { a.rawValue < b.rawValue }

    var multiplier: Double { [1.0, 1.25, 1.5, 2.0][rawValue] }
    var name: String { ["Resting", "Steady", "Thriving", "Peak"][rawValue] }
}

/// One night's sleep, from Apple Health or from the user tapping the hive to bed and awake.
struct SleepSummary: Codable, Equatable {
    enum Source: String, Codable { case health, manual }
    var source: Source
    var bedtime: Date
    var wake: Date
    var asleepSeconds: TimeInterval
    /// Overnight heart rate variability (ms) and resting heart rate (bpm), when a tracker gives them.
    var hrv: Double?
    var restingHR: Double?
    /// The user's own 14-day averages of the same.
    var hrvBaseline: Double?
    var restingHRBaseline: Double?
}

struct Vigor: Codable, Equatable {
    var level: VigorLevel
    /// The game day it applies to.
    var day: String
    /// 0...100, for the morning report.
    var score: Int
}

struct JournalEntry: Codable, Equatable {
    var day: String
    var wentWell: String
    var gotInTheWay: String
    var sealedAt: Date
}

struct NightShift: Codable, Equatable {
    var start: Date
    var end: Date
}

struct Streak: Codable, Equatable {
    var count = 0
    var best = 0
    /// The last game day with a deliberate action (a tick or a journal entry).
    var lastActionDay: String?
    var milestonesPaid: [Int] = []
}

struct SleepTargets: Codable, Equatable {
    /// Minutes after midnight, local time.
    var bedtimeMinutes = 23 * 60
    var wakeMinutes = 7 * 60
    var goalHours = 8.0
    var stepGoal = 8000
}

/// What happened since the last morning report, shown in the next one.
struct Tally: Codable, Equatable {
    var honeyRipened: Double = 0
    var pollenEarned: Double = 0
    var beesHatched = 0
    var buildsFinished: [StructureKind] = []
    var reservesUsed: Double = 0
    var streakLost = false
}

struct MorningReport: Codable, Equatable {
    var day: String
    var vigor: Vigor
    var sleep: SleepSummary?
    var tally: Tally
    var nightShiftKept: Bool
    var streak: Int
    /// The very first report of a new hive: a welcome, with no night behind it.
    var isFirstDay = false
}

/// Things that happened while time passed, for the hive screen to show.
enum GameEvent: Equatable {
    case buildFinished(StructureKind, level: Int)
    case foragersReturned(scout: String, nectar: Double)
    case beesHatched(Int)
    case streakSaved(honey: Double)
    case streakLost(was: Int)
    case milestone(days: Int)
}

/// The whole saved game. Plain data; the rules are in GameEngine.swift.
struct GameState: Codable, Equatable {
    var schema = 1
    var createdAt: Date
    /// Everything below is true as of this moment. `advance(to:)` moves it on.
    var clock: Date

    var nectar: Double = 0
    /// Nectar held by foragers waiting at the entrance because the cells are full.
    var nectarWaiting: Double = 0
    var honey: Double = Balance.startingHoney
    var pollen: Double = 0
    var royalJelly = 0
    var bees = Balance.startingBees
    /// Fraction of the next bee that has been raised.
    var broodProgress: Double = 0

    var levels: [StructureKind: Int] = [.queensChamber: 1, .nectarCells: 1, .honeyStores: 1, .waxWorks: 1]
    var builds: [Build] = []
    var trips: [ForagerTrip] = []

    var tasks: [TaskItem] = []
    var habits: [Habit] = []
    var lastTickAt: Date?
    var journal: [JournalEntry] = []

    var targets = SleepTargets()
    var vigor: Vigor?
    /// Thriving-or-better nights in a row, for Peak.
    var thrivingRun = 0
    var nightShift: NightShift?
    /// Set when the hive is put to bed, cleared by the morning report.
    var inBedSince: Date?
    /// Whether that bedtime was on time (the night shift ran).
    var bedOnTime = false
    var lastReportDay: String?
    var streak = Streak()
    var tally = Tally()

    init(now: Date) {
        createdAt = now
        clock = now
    }

    func level(_ kind: StructureKind) -> Int { levels[kind] ?? 0 }
    var nectarCap: Double { Balance.nectarCap(cellsLevel: level(.nectarCells)) }
    var honeyCap: Double { Balance.honeyCap(storesLevel: level(.honeyStores)) }
    var pollenCap: Double { Balance.pollenCap(nurseryLevel: level(.broodNursery)) }
    var beeCap: Int { Balance.beeCap(nurseryLevel: level(.broodNursery)) }
    var builderTeams: Int { Balance.builderTeams(waxWorksLevel: level(.waxWorks)) }
    var freeBuilderTeams: Int { max(0, builderTeams - builds.count) }
    var foragersWaiting: Bool { nectarWaiting > 0.5 }
}
