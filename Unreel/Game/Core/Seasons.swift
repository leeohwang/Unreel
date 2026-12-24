import Foundation

// Bloom seasons. Every calendar month is one season, named after a plant that really
// flowers then. Normal play earns petals, petals fill a 30-step track, and each step
// holds a reward to claim. Three of the steps hold things that can only be earned in
// that month: two flowers for the comb and the season's emblem.
//
// Everything saved here hangs off `GameState.season`, which is optional, so hives
// saved before seasons existed still load.

extension Balance {
    static let seasonSteps = 30
    /// Petals for one step, for a hive that plays the whole month. A hive that joins
    /// later in the month pays less per step, so the track can still be finished.
    static let seasonStepCost = 10
    static let seasonMinStepCost = 3

    static let petalsPerTask = 2
    static let petalsPerJournal = 3
    static let petalsPerDance = 1
    /// Once a day, for a night at Steady or better.
    static let petalsPerSteadyNight = 2
    /// Once a day, for the day's first deliberate action (the one that keeps the streak).
    static let petalsPerStreakDay = 3

    static let seasonDecorationSteps = [8: 1, 22: 2]
    static let seasonJellySteps = [5, 15, 25]

    /// Decoration variants from here up are seasonal ones (see `SeasonBook.variant`).
    static let firstSeasonVariant = 1000

    /// What a step of the track holds. The same pattern every season.
    static func seasonReward(step: Int) -> SeasonReward {
        if step >= seasonSteps { return .emblem }
        if let slot = seasonDecorationSteps[step] { return .decoration(slot: slot) }
        if seasonJellySteps.contains(step) { return .jelly(1) }
        if step % 3 == 0 { return .pollen(30) }
        return .honey(Double(20 + 2 * step))
    }
}

/// The plant a season is named after. `plant` is the month (1...12) it flowers in
/// north of the equator; south of it the same plants come six months later.
struct Bloom: Equatable, Identifiable {
    var plant: Int
    var key: String
    var name: String
    /// Petal colour as 0xRRGGBB, for the placeholder art.
    var color: Int

    var id: Int { plant }
    /// The field guide entry the season unlocks.
    var guideID: String { "flower-\(key)" }

    static let all: [Bloom] = [
        Bloom(plant: 1, key: "snowdrop", name: "Snowdrop", color: 0xEAF4EC),
        Bloom(plant: 2, key: "crocus", name: "Crocus", color: 0x9B6BD6),
        Bloom(plant: 3, key: "willow", name: "Willow", color: 0xC9D65A),
        Bloom(plant: 4, key: "dandelion", name: "Dandelion", color: 0xF6C928),
        Bloom(plant: 5, key: "apple", name: "Apple blossom", color: 0xF7C6D0),
        Bloom(plant: 6, key: "clover", name: "Clover", color: 0xF2E8F0),
        Bloom(plant: 7, key: "linden", name: "Linden", color: 0xE6E08A),
        Bloom(plant: 8, key: "sunflower", name: "Sunflower", color: 0xF2A51E),
        Bloom(plant: 9, key: "goldenrod", name: "Goldenrod", color: 0xE3B81C),
        Bloom(plant: 10, key: "ivy", name: "Ivy", color: 0xA9C26B),
        Bloom(plant: 11, key: "mahonia", name: "Mahonia", color: 0xF1DD4A),
        Bloom(plant: 12, key: "hellebore", name: "Hellebore", color: 0xD9A7C7),
    ]

    static func plant(_ plant: Int) -> Bloom { all[(max(1, plant) - 1) % 12] }

    /// The bloom of a calendar month.
    static func of(month: Int, southern: Bool) -> Bloom {
        plant(southern ? (month + 5) % 12 + 1 : month)
    }
}

enum SeasonReward: Equatable {
    case honey(Double)
    case pollen(Double)
    case jelly(Int)
    /// One of the season's two flowers for the comb.
    case decoration(slot: Int)
    /// The season's emblem, for finishing the whole track.
    case emblem

    /// The ones that can't be earned once the month is over.
    var isKeepsake: Bool {
        switch self {
        case .decoration, .emblem: return true
        default: return false
        }
    }
}

/// What play earns petals.
enum PetalSource {
    case task, journal, dance, steadyNight, streakDay

    var petals: Int {
        switch self {
        case .task: return Balance.petalsPerTask
        case .journal: return Balance.petalsPerJournal
        case .dance: return Balance.petalsPerDance
        case .steadyNight: return Balance.petalsPerSteadyNight
        case .streakDay: return Balance.petalsPerStreakDay
        }
    }
}

/// This month's track.
struct SeasonRun: Codable, Equatable {
    /// The month, as "2026-12".
    var id: String
    /// Which plant it is named after (1...12, see `Bloom`).
    var plant: Int
    var joinedDay: String
    var stepCost: Int
    var petals = 0
    var claimed: [Int] = []
    /// The last game day that paid for a Steady night, and for the streak's action.
    var steadyDay: String?
    var streakDay: String?
    /// Steps the player has already been shown reaching.
    var seenSteps = 0

    var steps: Int { min(Balance.seasonSteps, petals / max(1, stepCost)) }
    var claimable: [Int] { steps > 0 ? (1...steps).filter { !claimed.contains($0) } : [] }
}

/// A season that is over.
struct SeasonRecord: Codable, Equatable, Identifiable {
    var id: String
    var plant: Int
    var steps: Int
}

struct SeasonBook: Codable, Equatable {
    var current: SeasonRun?
    var past: [SeasonRecord] = []
    /// Seasonal decoration variants the hive owns.
    var decorations: [Int] = []
    /// Seasons ("2026-12") whose emblem the hive earned.
    var emblems: [String] = []
    /// The emblem shown next to the hive's name, if the player picked one.
    var emblem: String?
    /// True south of the equator, where the plants come six months later.
    var southern: Bool?

    /// The decoration variant of a season's flower: year, plant and slot in one number.
    static func variant(season id: String, plant: Int, slot: Int) -> Int {
        (Int(id.prefix(4)) ?? 0) * 1000 + plant * 10 + slot
    }

    /// The plant and slot (1 or 2) a seasonal decoration variant shows.
    static func look(ofVariant variant: Int) -> (bloom: Bloom, slot: Int)? {
        guard variant >= Balance.firstSeasonVariant else { return nil }
        return (Bloom.plant((variant / 10) % 100), variant % 10)
    }
}

/// The season as the screens need it.
struct SeasonProgress: Equatable {
    var id: String
    var bloom: Bloom
    var petals: Int
    var stepCost: Int
    /// Steps reached, 0...30.
    var steps: Int
    var claimable: [Int]
    var claimed: [Int]
    /// Petals toward the next step.
    var intoStep: Int
    /// Whole days left after today.
    var daysLeft: Int

    var isComplete: Bool { steps >= Balance.seasonSteps }
}

extension GameState {
    /// Whether the season track is running for this hive. Petals only count while it is.
    var seasonOpen: Bool { introDone && unlocked(.season) }

    /// The month a moment belongs to, as "2026-12" (by game day, so it turns at 4 am).
    static func seasonID(of date: Date, calendar: Calendar = .current) -> String {
        String(day(of: date, calendar: calendar).prefix(7))
    }

    /// The game days of a month and how many are left after `day`.
    private static func monthDays(of day: String, calendar: Calendar) -> (total: Int, left: Int) {
        let p = day.split(separator: "-").compactMap { Int($0) }
        guard p.count == 3, let noon = calendar.date(from: DateComponents(year: p[0], month: p[1], day: p[2], hour: 12)),
              let total = calendar.range(of: .day, in: .month, for: noon)?.count else { return (30, 0) }
        return (total, max(0, total - p[2]))
    }

    /// Opens this month's track, and closes last month's, when the month has turned.
    /// Called at the end of `advance(to:)` and before petals are added.
    mutating func settleSeason(now: Date, calendar: Calendar = .current) {
        guard seasonOpen else { return }
        let id = GameState.seasonID(of: now, calendar: calendar)
        guard season?.current?.id != id else { return }
        var book = season ?? SeasonBook()
        if let old = book.current {
            // Whatever was reached but not claimed is handed over, so nothing earned is lost.
            for step in old.claimable { pay(Balance.seasonReward(step: step), from: old, into: &book) }
            book.past.append(SeasonRecord(id: old.id, plant: old.plant, steps: old.steps))
        }
        let today = GameState.day(of: now, calendar: calendar)
        let days = GameState.monthDays(of: today, calendar: calendar)
        let month = Int(id.suffix(2)) ?? 1
        let bloom = Bloom.of(month: month, southern: book.southern ?? false)
        // A hive that joins late pays less per step: the same share of the month, the same share of the cost.
        let share = Double(days.left + 1) / Double(max(1, days.total))
        let cost = max(Balance.seasonMinStepCost, Int((Double(Balance.seasonStepCost) * share).rounded(.up)))
        book.current = SeasonRun(id: id, plant: bloom.plant, joinedDay: today, stepCost: cost)
        season = book
        discover(bloom.guideID, now: now)
    }

    /// Adds the petals for something the player did. Nothing counts while the hive is wintering.
    mutating func earnPetals(_ source: PetalSource, now: Date, calendar: Calendar = .current) {
        guard seasonOpen, !isWintering else { return }
        settleSeason(now: now, calendar: calendar)
        guard var run = season?.current else { return }
        let today = GameState.day(of: now, calendar: calendar)
        switch source {
        case .steadyNight:
            guard run.steadyDay != today else { return }
            run.steadyDay = today
        case .streakDay:
            guard run.streakDay != today else { return }
            run.streakDay = today
        default: break
        }
        run.petals += source.petals
        season?.current = run
    }

    /// Petals from outside normal play (the first week's gift).
    mutating func grantSeasonPetals(_ count: Int, now: Date, calendar: Calendar = .current) {
        guard seasonOpen, count > 0 else { return }
        settleSeason(now: now, calendar: calendar)
        season?.current?.petals += count
    }

    /// Nil until the first season has opened.
    func seasonProgress(now: Date, calendar: Calendar = .current) -> SeasonProgress? {
        guard seasonOpen, let run = season?.current else { return nil }
        let days = GameState.monthDays(of: GameState.day(of: now, calendar: calendar), calendar: calendar)
        let live = run.id == GameState.seasonID(of: now, calendar: calendar)
        return SeasonProgress(id: run.id, bloom: Bloom.plant(run.plant), petals: run.petals, stepCost: run.stepCost,
                              steps: run.steps, claimable: run.claimable, claimed: run.claimed,
                              intoStep: run.steps >= Balance.seasonSteps ? 0 : run.petals % max(1, run.stepCost),
                              daysLeft: live ? days.left : 0)
    }

    /// Steps reached since the player last looked, for a toast. Call `markSeasonSeen()` after showing it.
    var unseenSeasonSteps: Int {
        guard seasonOpen, let run = season?.current else { return 0 }
        return max(0, run.steps - run.seenSteps)
    }

    mutating func markSeasonSeen() {
        guard let run = season?.current, run.seenSteps != run.steps else { return }
        season?.current?.seenSteps = run.steps
    }

    /// Takes the reward of a reached step. Returns nil when the step isn't reached or is already taken.
    @discardableResult
    mutating func claimSeasonStep(_ step: Int, now: Date, calendar: Calendar = .current) -> SeasonReward? {
        guard seasonOpen, var book = season, var run = book.current, run.claimable.contains(step) else { return nil }
        let reward = Balance.seasonReward(step: step)
        run.claimed.append(step)
        book.current = run
        pay(reward, from: run, into: &book)
        season = book
        return reward
    }

    /// Season gifts may go over the stores' room: a gift is never turned away.
    private mutating func pay(_ reward: SeasonReward, from run: SeasonRun, into book: inout SeasonBook) {
        switch reward {
        case .honey(let amount): honey += amount
        case .pollen(let amount): pollen += amount
        case .jelly(let count): royalJelly += count
        case .decoration(let slot):
            let variant = SeasonBook.variant(season: run.id, plant: run.plant, slot: slot)
            if !book.decorations.contains(variant) { book.decorations.append(variant) }
        case .emblem:
            if !book.emblems.contains(run.id) { book.emblems.append(run.id) }
            if book.emblem == nil { book.emblem = run.id }
        }
    }

    // MARK: Keepsakes

    /// Seasonal flowers the hive may place, newest first.
    var seasonDecorations: [Int] { (season?.decorations ?? []).reversed() }

    func ownsDecoration(_ variant: Int) -> Bool {
        variant < Balance.firstSeasonVariant || (season?.decorations ?? []).contains(variant)
    }

    /// The plant of a season the hive has played (this one or an earlier one).
    func bloom(ofSeason id: String) -> Bloom? {
        if let run = season?.current, run.id == id { return Bloom.plant(run.plant) }
        return season?.past.first { $0.id == id }.map { Bloom.plant($0.plant) }
    }

    /// The emblem shown by the hive's name.
    var shownEmblem: Bloom? { season?.emblem.flatMap { bloom(ofSeason: $0) } }

    /// Picks which earned emblem to show, or none.
    mutating func setEmblem(_ id: String?) {
        guard id == nil || season?.emblems.contains(id ?? "") == true else { return }
        season?.emblem = id
    }

    /// Which half of the world the player is in, set by the app from the phone's region.
    /// It only changes which plant later seasons are named after.
    mutating func setSouthern(_ southern: Bool) {
        guard (season?.southern ?? false) != southern else { return }
        var book = season ?? SeasonBook()
        book.southern = southern
        season = book
    }
}
