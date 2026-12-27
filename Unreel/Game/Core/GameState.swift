import Foundation

/// Everything that can stand on the comb.
enum StructureKind: String, Codable, CaseIterable, Hashable {
    case queensChamber, broodNursery, nectarCells, ripeningGallery, honeyStores, waxWorks
    case pollenPantry, guardPost, wall, decoration

    /// The chambers of the core loop, in the order lists show them.
    static let chambers: [StructureKind] = [.queensChamber, .broodNursery, .nectarCells, .ripeningGallery,
                                            .honeyStores, .waxWorks, .pollenPantry, .guardPost]

    /// Walls and decorations are set down at once: no builders, no levels.
    var isInstant: Bool { self == .wall || self == .decoration }

    var name: String {
        switch self {
        case .queensChamber: return "Queen's Chamber"
        case .broodNursery: return "Brood Nursery"
        case .nectarCells: return "Nectar Cells"
        case .ripeningGallery: return "Ripening Gallery"
        case .honeyStores: return "Honey Stores"
        case .waxWorks: return "Wax Works"
        case .pollenPantry: return "Pollen Pantry"
        case .guardPost: return "Guard Post"
        case .wall: return "Propolis Wall"
        case .decoration: return "Decoration"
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
        case .pollenPantry: return "Extra room for pollen, so long locked stretches are not wasted."
        case .guardPost: return "Guard bees watch from here and drive wasps away."
        case .wall: return "A ridge of propolis that slows wasps down."
        case .decoration: return "A flower for the comb. It only looks nice."
        }
    }
}

/// How a task is confirmed, which sets its pay (1x, 2x, 3x).
enum Confirmation: String, Codable {
    /// The user ticks it off.
    case selfReported
    /// Done inside the app (the evening journal, a focus timer, a photo).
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
    /// For proven tasks: the focus timer or photo it asks for (see Proof.swift).
    var proof: ProofPlan?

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
    /// For proven habits: the focus timer or photo each day's task asks for.
    var proof: ProofPlan?
}

/// Foragers out after a ticked task. Their nectar lands when they return.
struct ForagerTrip: Codable, Identifiable, Equatable {
    var id = UUID()
    var scout: String
    var nectar: Double
    var leftAt: Date
    var returnsAt: Date
    var taskTitle: String
    /// The flower patch the scout is leading them to (missing in older saves).
    var patchID: UUID?
}

/// A cell of the comb, in axial hex coordinates. (0, 0) is the middle of the hive.
/// `q` runs to the right and `r` runs down and to the right, so a cell's place on
/// screen is x = q + r / 2, y = r (times the cell size).
struct Hex: Codable, Hashable {
    var q: Int
    var r: Int

    init(_ q: Int, _ r: Int) { self.q = q; self.r = r }

    static func + (a: Hex, b: Hex) -> Hex { Hex(a.q + b.q, a.r + b.r) }

    /// Steps from one cell to another.
    func distance(to o: Hex) -> Int {
        let dq = q - o.q, dr = r - o.r
        return max(abs(dq), abs(dr), abs(dq + dr))
    }

    static let zero = Hex(0, 0)
    static let neighbors = [Hex(1, 0), Hex(1, -1), Hex(0, -1), Hex(-1, 0), Hex(-1, 1), Hex(0, 1)]
}

/// One thing standing on the comb. Level 0 means it is still being built for the first time.
struct Structure: Codable, Identifiable, Equatable {
    var id = UUID()
    var kind: StructureKind
    var level: Int
    /// The anchor cell; `cells` are the ones it covers.
    var at: Hex
    /// Which look a decoration has.
    var variant: Int?
    /// An old chamber brought back from its ruins. It comes on top of how many the hive may build.
    var restored: Bool?

    var cells: [Hex] { Balance.footprint(kind).map { $0 + at } }
}

/// Something on the comb that builders can clear away: litter, or a rock too big for a bee to move, or an old
/// chamber in ruins that they can repair.
struct Obstacle: Codable, Identifiable, Equatable {
    var id = UUID()
    /// 0 twig, 1 pebble, 2 leaf, 3 rock, 4 boulder, 5 and up a chamber in ruins (`Balance.ruins`).
    var look: Int
    /// The anchor cell; `cells` are the ones it covers.
    var at: Hex

    var cells: [Hex] { Balance.obstacleFootprint(look).map { $0 + at } }
    var isRock: Bool { look == 3 || look == 4 }
    /// The chamber this was, if it is one in ruins. Ruins are repaired, not cleared.
    var ruin: StructureKind? { Balance.ruins[look] }
}

/// Builders clearing an obstacle.
struct Clearing: Codable, Identifiable, Equatable {
    var id = UUID()
    var obstacleID: UUID
    var totalWork: TimeInterval
    var remainingWork: TimeInterval
}

/// Where the player is in the guided intro.
struct IntroProgress: Codable, Equatable {
    var step = 0
    var done = false
}

struct Build: Codable, Identifiable, Equatable {
    var id = UUID()
    /// The structure being built or upgraded (missing in saves from before chambers had places).
    var structureID: UUID?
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
    /// Who grew up, who left and what the night shift did. Missing in reports from before roles.
    var colony: ColonyNews?
}

/// Things that happened while time passed, for the hive screen to show.
enum GameEvent: Equatable {
    case buildFinished(StructureKind, level: Int)
    case foragersReturned(scout: String, nectar: Double)
    case beesHatched(Int)
    case streakSaved(honey: Double)
    case streakLost(was: Int)
    case milestone(days: Int)
    case cleared(pollen: Double)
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

    /// Saves from before chambers had places kept one level per kind here. Not used any more;
    /// `migrate()` turns it into `placed`.
    var levels: [StructureKind: Int] = [:]
    var builds: [Build] = []
    // Everything added after the first version is optional, so older saves still load.
    /// Everything standing on the comb. Read it through `structures`.
    var placed: [Structure]?
    var obstacles: [Obstacle]?
    /// The big rocks and the ruins have been laid on this comb. Nil in saves from before there were any.
    var rocksLaid: Bool?
    var clears: [Clearing]?
    var hiveName: String?
    /// Nil in saves from before the intro existed: those hives have nothing to be shown.
    var intro: IntroProgress?
    /// The weekly goal and the wasp raid (Week.swift). Nil in saves from before weeks existed.
    var week: WeekState?
    /// Flower patches, scouts' records and dances waiting to be read (Meadow.swift).
    var meadow: Meadow?
    var trips: [ForagerTrip] = []

    var tasks: [TaskItem] = []
    var habits: [Habit] = []
    var lastTickAt: Date?
    var journal: [JournalEntry] = []
    /// The focus timer, skipped habits and the Journal Comb's collection (see Proof.swift).
    var records: HiveRecords?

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

    // Roles, the night shift and the field guide (Roles.swift, NightShift.swift, FieldGuide.swift).
    /// The bees by hatch day. Read them through `cohorts(at:)`, which also covers saves without it.
    var beeCohorts: [BeeCohort]?
    /// Bees that left of old age since the last morning report.
    var retiredSinceReport: Int?
    /// What the builders got done in the latest night shift.
    var lastNight: NightSummary?
    /// Field guide entries the player has met, and when.
    var fieldGuide: [String: Date]?
    /// Entries the player has opened.
    var fieldGuideRead: [String]?
    /// The month's bloom track and the keepsakes earned from past ones (Seasons.swift).
    var season: SeasonBook?
    /// Winter mode, the last time the game was open, and any nectar flow (Winter.swift).
    var winter: WinterBook?
    /// Swarming: the house hunt, the homes' lasting perks and the daughter colonies (Swarm.swift).
    var swarm: SwarmState?
    /// The scripted first week of a new hive (FirstWeek.swift). Nil in hives that never had one.
    var firstWeek: FirstWeekState?
    /// Honey that has ripened in the Nectar Cells and waits there to be collected (Collect.swift).
    /// Nil in saves from before collecting; read it through `waiting(.honey)`.
    var ripeHoney: Double?
    /// Pollen waiting at the Queen's Chamber to be collected.
    var pollenWaiting: Double?

    /// A new hive: the four starting chambers stand in the middle of the comb, with
    /// rocks around them, twigs, pebbles and leaves further out, and the intro still to come.
    init(now: Date) {
        createdAt = now
        clock = now
        placed = Balance.startingStructures
        obstacles = Balance.startingObstacles
        layRocks()
        intro = IntroProgress()
    }

    var structures: [Structure] { placed ?? [] }

    /// The highest level of `kind` on the comb (0 when there is none, or it is still being built).
    func level(_ kind: StructureKind) -> Int { structures.filter { $0.kind == kind }.map(\.level).max() ?? 0 }
    func count(_ kind: StructureKind) -> Int { structures.filter { $0.kind == kind }.count }
    /// How many of `kind` use up what the Queen's Chamber allows (`Balance.maxCount`).
    func countTowardLimit(_ kind: StructureKind) -> Int { structures.filter { $0.kind == kind && $0.restored != true }.count }
    func structure(_ id: UUID) -> Structure? { structures.first { $0.id == id } }
    func build(for structureID: UUID) -> Build? { builds.first { $0.structureID == structureID } }

    private func built(_ kind: StructureKind) -> [Structure] { structures.filter { $0.kind == kind && $0.level > 0 } }

    /// Several Nectar Cells or Honey Stores add their room together.
    var nectarCap: Double { max(Balance.nectarCap(cellsLevel: 1), built(.nectarCells).reduce(0) { $0 + Balance.nectarCap(cellsLevel: $1.level) }) }
    var honeyCap: Double { max(Balance.honeyCap(storesLevel: 1), built(.honeyStores).reduce(0) { $0 + Balance.honeyCap(storesLevel: $1.level) }) * swarmBoost(.honeyRoom) }
    var pollenCap: Double {
        Balance.pollenCap(nurseryLevel: level(.broodNursery)) + built(.pollenPantry).reduce(0) { $0 + Balance.pantryPollen(level: $1.level) }
    }
    var beeCap: Int { Balance.beeCap(nurseryLevel: level(.broodNursery)) }
    var builderTeams: Int { Balance.builderTeams(waxWorksLevel: level(.waxWorks)) }
    var freeBuilderTeams: Int { max(0, builderTeams - builds.count - (clears ?? []).count) }
    /// How well the hive stands up to wasps.
    var guardStrength: Int { built(.guardPost).reduce(0) { $0 + $1.level } }
    var introDone: Bool { intro?.done ?? true }
    var foragersWaiting: Bool { nectarWaiting > 0.5 }
}
