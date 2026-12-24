import Foundation

/// The jobs a worker bee moves through as she ages, plus the drones.
///
/// Real workers take jobs in a set order: nursing first, then building wax,
/// handling nectar, guarding, and foraging from about three weeks old. The game
/// keeps that order. How many bees a job can hold comes from the chambers the
/// player has built, and bees that find their job full move on to the next one.
enum BeeRole: String, Codable, CaseIterable, Hashable {
    case nurse, builder, receiver, fanner
    case guardBee = "guard"
    case undertaker, forager, scout, drone

    var name: String {
        switch self {
        case .nurse: return "Nurse"
        case .builder: return "Builder"
        case .receiver: return "Receiver"
        case .fanner: return "Fanner"
        case .guardBee: return "Guard"
        case .undertaker: return "Undertaker"
        case .forager: return "Forager"
        case .scout: return "Scout"
        case .drone: return "Drone"
        }
    }

    var plural: String { name + "s" }

    /// The field guide entry about this role.
    var guideID: String { "role-" + rawValue }
}

/// Bees that hatched on the same game day. Their age decides their job.
struct BeeCohort: Codable, Equatable {
    /// The game day they hatched ("2026-12-23").
    var day: String
    var count: Int
}

/// Who does what in the hive at one moment.
struct Roster: Equatable {
    var counts: [BeeRole: Int] = [:]
    /// How many bees each job has room for (nil for foragers: there is always room outside).
    var room: [BeeRole: Int] = [:]

    func count(_ role: BeeRole) -> Int { counts[role] ?? 0 }
    func room(_ role: BeeRole) -> Int? { role == .forager ? nil : (room[role] ?? 0) }
    /// Whether the hive has what this job needs (a chamber, or a Queen's Chamber level).
    func isOpen(_ role: BeeRole) -> Bool { role == .forager || (room[role] ?? 0) > 0 }
    /// Worker bees in all jobs. Drones are not workers.
    var workers: Int { counts.filter { $0.key != .drone }.values.reduce(0, +) }
}

extension Balance {
    // MARK: Roles

    /// The age in days at which a worker starts each step of her life, and the jobs of that
    /// step in the order they fill. A bee whose step is full takes the next step early.
    static let roleLadder: [(fromDay: Int, roles: [BeeRole])] = [
        (0, [.nurse]),
        (4, [.builder]),
        (9, [.receiver, .fanner]),
        (14, [.guardBee, .undertaker]),
        (21, [.scout, .forager]),
    ]
    /// Workers live this many days. Brood has to keep coming for the hive to stay full.
    static let lifespanDays = 42
    /// Old age never takes the hive below this many bees.
    static let minBees = startingBees
    /// The ages a hive's first bees (and the bees of a hive from before roles) are spread over.
    static let seedAgeSpan = 28

    static let nursesPerNurseryLevel = 4
    static let buildersPerTeam = 3
    static let receiversPerGalleryLevel = 3
    static let fannersPerGalleryLevel = 1
    static let guardsPerPostLevel = 4
    static let undertakersPerChamberLevel = 2
    static let fannerChamberLevel = 3
    static let undertakerChamberLevel = 4
    static let scoutChamberLevel = 2
    static let droneChamberLevel = 5
    static let drones = 3

    /// How many scouts the hive keeps at a Queen's Chamber level.
    static func scoutSlots(chamberLevel: Int) -> Int { max(0, chamberLevel - scoutChamberLevel + 1) }

    /// Each forager adds this share to every trip's nectar, up to `maxForagerBonus`.
    static let foragerBonusPerForager = 0.0075
    /// Each nurse raises brood this much faster.
    static let hatchBonusPerNurse = 0.05
    /// Each receiver or fanner ripens nectar this much faster.
    static let ripenBonusPerReceiver = 0.05
    static let ripenBonusPerFanner = 0.05
    /// Each builder makes building this much faster.
    static let buildBonusPerBuilder = 0.02
}

extension GameState {

    // MARK: Ages

    /// The bees by hatch day, always adding up to `bees`. A hive from before bees had ages
    /// gets its bees spread over the first four weeks of life, so every job has someone.
    func cohorts(at date: Date? = nil, calendar: Calendar = .current) -> [BeeCohort] {
        let today = GameState.day(of: date ?? clock, calendar: calendar)
        guard var list = beeCohorts else { return GameState.seedCohorts(bees, today: today, calendar: calendar) }
        list.sort { $0.day < $1.day }
        var sum = list.reduce(0) { $0 + $1.count }
        if sum < bees {
            // Bees added without a hatch day count as hatched today.
            list.append(BeeCohort(day: today, count: bees - sum))
        }
        // Bees taken away go from the oldest first.
        while sum > bees, !list.isEmpty {
            let take = min(list[0].count, sum - bees)
            list[0].count -= take
            sum -= take
            if list[0].count == 0 { list.removeFirst() }
        }
        return GameState.merged(list)
    }

    static func seedCohorts(_ count: Int, today: String, calendar: Calendar) -> [BeeCohort] {
        guard count > 0 else { return [] }
        var list: [BeeCohort] = []
        for i in 0..<count {
            let age = i * Balance.seedAgeSpan / count
            list.append(BeeCohort(day: day(today, minus: age, calendar: calendar), count: 1))
        }
        return merged(list)
    }

    private static func merged(_ list: [BeeCohort]) -> [BeeCohort] {
        var byDay: [String: Int] = [:]
        for c in list where c.count > 0 { byDay[c.day, default: 0] += c.count }
        return byDay.keys.sorted().map { BeeCohort(day: $0, count: byDay[$0] ?? 0) }
    }

    /// The game day `days` before `day`.
    static func day(_ day: String, minus days: Int, calendar: Calendar = .current) -> String {
        let p = day.split(separator: "-").compactMap { Int($0) }
        guard p.count == 3, let noon = calendar.date(from: DateComponents(year: p[0], month: p[1], day: p[2], hour: 12)),
              let back = calendar.date(byAdding: .day, value: -days, to: noon) else { return day }
        let c = calendar.dateComponents([.year, .month, .day], from: back)
        return String(format: "%04d-%02d-%02d", c.year ?? 0, c.month ?? 0, c.day ?? 0)
    }

    /// How many bees are each age (in days) at `date`.
    func beeAges(at date: Date? = nil, calendar: Calendar = .current) -> [(age: Int, count: Int)] {
        let today = GameState.day(of: date ?? clock, calendar: calendar)
        return cohorts(at: date, calendar: calendar).map {
            (max(0, GameState.days(from: $0.day, to: today, calendar: calendar)), $0.count)
        }
    }

    // MARK: Jobs

    /// How many bees each job has room for, from the chambers that stand.
    func roleRoom() -> [BeeRole: Int] {
        let chamber = level(.queensChamber)
        let gallery = level(.ripeningGallery)
        return [
            .nurse: Balance.nursesPerNurseryLevel * level(.broodNursery),
            .builder: Balance.buildersPerTeam * builderTeams,
            .receiver: Balance.receiversPerGalleryLevel * gallery,
            .fanner: chamber >= Balance.fannerChamberLevel ? Balance.fannersPerGalleryLevel * gallery : 0,
            .guardBee: Balance.guardsPerPostLevel * guardStrength,
            .undertaker: chamber >= Balance.undertakerChamberLevel
                ? Balance.undertakersPerChamberLevel * (chamber - Balance.undertakerChamberLevel + 1) : 0,
            .scout: Balance.scoutSlots(chamberLevel: chamber),
            .drone: chamber >= Balance.droneChamberLevel ? Balance.drones : 0,
        ]
    }

    /// Who does what at `date` (now, when nil). Bees take the job of their age; when that job
    /// is full or the hive has no chamber for it yet, they move on to the next job early, and
    /// whoever is left forages.
    func roster(at date: Date? = nil, calendar: Calendar = .current) -> Roster {
        let room = roleRoom()
        var roster = Roster(counts: [:], room: room)
        let ages = beeAges(at: date, calendar: calendar)
        var carried = 0
        for (i, step) in Balance.roleLadder.enumerated() {
            let nextFrom = i + 1 < Balance.roleLadder.count ? Balance.roleLadder[i + 1].fromDay : Int.max
            var pool = carried + ages.filter { $0.age >= step.fromDay && $0.age < nextFrom }.reduce(0) { $0 + $1.count }
            for role in step.roles {
                let take = role == .forager ? pool : min(pool, room[role] ?? 0)
                if take > 0 { roster.counts[role] = take }
                pool -= take
            }
            carried = pool
        }
        if let drones = room[.drone], drones > 0 { roster.counts[.drone] = drones }
        return roster
    }

    /// Bees guarding the entrance right now. None until a Guard Post stands.
    var guardBees: Int { roster().count(.guardBee) }
    var undertakerBees: Int { roster().count(.undertaker) }
    var scoutBees: Int { roster().count(.scout) }
    var foragerBees: Int { roster().count(.forager) }

    // MARK: What the jobs do

    /// The share foragers add to every trip's nectar.
    func foragerBonus(at date: Date? = nil, calendar: Calendar = .current) -> Double {
        min(Balance.maxForagerBonus, Double(roster(at: date, calendar: calendar).count(.forager)) * Balance.foragerBonusPerForager)
    }

    func hatchMultiplier(_ roster: Roster) -> Double { 1 + Double(roster.count(.nurse)) * Balance.hatchBonusPerNurse }

    func ripenMultiplier(_ roster: Roster) -> Double {
        1 + Double(roster.count(.receiver)) * Balance.ripenBonusPerReceiver + Double(roster.count(.fanner)) * Balance.ripenBonusPerFanner
    }

    func buildMultiplier(_ roster: Roster) -> Double { 1 + Double(roster.count(.builder)) * Balance.buildBonusPerBuilder }

    // MARK: Hatching, growing up, old age

    /// Gives newly hatched bees their hatch day. Call right after `bees` went up by `count`.
    mutating func noteHatched(_ count: Int, at date: Date, calendar: Calendar = .current) {
        guard count > 0 else { return }
        // The bees that were there before keep their ages.
        bees -= count
        var list = cohorts(at: date, calendar: calendar)
        bees += count
        list.append(BeeCohort(day: GameState.day(of: date, calendar: calendar), count: count))
        beeCohorts = GameState.merged(list)
    }

    /// Bees past their lifespan leave the hive, oldest first, but never below `Balance.minBees`.
    /// Also writes the ages into a save that had none. Returns how many left.
    @discardableResult
    mutating func settleAges(at date: Date, calendar: Calendar = .current) -> Int {
        let today = GameState.day(of: date, calendar: calendar)
        var list = cohorts(at: date, calendar: calendar)
        var gone = 0
        while bees - gone > Balance.minBees, let oldest = list.first,
              GameState.days(from: oldest.day, to: today, calendar: calendar) >= Balance.lifespanDays {
            let take = min(oldest.count, bees - gone - Balance.minBees)
            list[0].count -= take
            gone += take
            if list[0].count == 0 { list.removeFirst() } else { break }
        }
        bees -= gone
        if beeCohorts != list { beeCohorts = list }
        if gone > 0 { retiredSinceReport = (retiredSinceReport ?? 0) + gone }
        return gone
    }

    /// The bees that start a new job on the game day of `date`, for the morning report.
    /// Counts by age only, so a bee who took her job early is not counted twice.
    func graduations(on date: Date, calendar: Calendar = .current) -> [(role: BeeRole, count: Int)] {
        let roster = roster(at: date, calendar: calendar)
        let ages = beeAges(at: date, calendar: calendar)
        var out: [(BeeRole, Int)] = []
        for step in Balance.roleLadder where step.fromDay > 0 {
            let count = ages.filter { $0.age == step.fromDay }.reduce(0) { $0 + $1.count }
            // Named after the first job of the step that the hive has room for.
            guard count > 0, let role = step.roles.contains(.forager) ? .forager : step.roles.first(where: { roster.isOpen($0) }) else { continue }
            out.append((role, count))
        }
        return out
    }
}
