import Foundation

/// Swarming: how a full hive starts again somewhere better.
///
/// A real colony reproduces by swarming. The old queen leaves with about half the
/// bees, scouts search for a new home and dance for the sites they like, and when
/// enough scouts gather at one site the swarm flies there. The game keeps that shape:
///
/// 1. Swarm fever. The Queen's Chamber is at its top level and the hive is nearly full.
/// 2. The player raises a new queen with royal jelly. Scouts propose three sites,
///    each with a lasting perk.
/// 3. House hunting. The player favours a site. Every day with a deliberate action sends
///    scouts there; a day with none lets scouts drift to a rival site.
/// 4. The first site with a quorum wins, and the player chooses when to lift off.
/// 5. The old hive stays behind as a daughter colony that sends honey every day. The new
///    hive starts small, with the perk, half the bees and a little honey carried along.
///
/// Everything is saved under one optional field, `GameState.swarm`.

/// What a home gives the hive, for good.
enum SwarmPerk: String, Codable, CaseIterable, Hashable {
    case ripening, nectar, building, hatching, pollen, honeyRoom

    /// The share one home with this perk adds.
    var share: Double {
        switch self {
        case .ripening: return 0.25
        case .nectar: return 0.10
        case .building: return 0.20
        case .hatching: return 0.25
        case .pollen: return 0.20
        case .honeyRoom: return 0.25
        }
    }

    /// A few words for a list ("Faster ripening").
    var name: String {
        switch self {
        case .ripening: return "Faster ripening"
        case .nectar: return "More nectar per trip"
        case .building: return "Faster building"
        case .hatching: return "Faster hatching"
        case .pollen: return "More pollen"
        case .honeyRoom: return "More honey room"
        }
    }
}

/// The places a swarm can move to.
enum HomeSite: String, Codable, CaseIterable, Hashable {
    case hollowOak, cloverBank, stoneWall, sunnyLedge, orchardBough, cedarLoft

    var name: String {
        switch self {
        case .hollowOak: return "Hollow Oak"
        case .cloverBank: return "Clover Bank"
        case .stoneWall: return "Old Stone Wall"
        case .sunnyLedge: return "Sunny Ledge"
        case .orchardBough: return "Orchard Bough"
        case .cedarLoft: return "Cedar Loft"
        }
    }

    var perk: SwarmPerk {
        switch self {
        case .hollowOak: return .ripening
        case .cloverBank: return .nectar
        case .stoneWall: return .building
        case .sunnyLedge: return .hatching
        case .orchardBough: return .pollen
        case .cedarLoft: return .honeyRoom
        }
    }

    /// One real reason bees would like it.
    var blurb: String {
        switch self {
        case .hollowOak: return "A dry cavity high in an old oak. Warm, still air dries nectar quickly."
        case .cloverBank: return "A hollow log beside a bank of clover. The foragers barely have to fly."
        case .stoneWall: return "A gap in a sun-warmed wall. Wax stays soft, so comb goes up fast."
        case .sunnyLedge: return "A sheltered ledge that catches the morning sun. Brood stays warm."
        case .orchardBough: return "A hollow bough in an orchard. Blossom pollen is everywhere."
        case .cedarLoft: return "A roomy loft under cedar shingles. Space for far more honey."
        }
    }
}

/// One site the scouts have proposed, and how many scouts are gathered there.
struct SiteOffer: Codable, Equatable, Identifiable {
    var site: HomeSite
    var scouts: Int = 0
    var id: String { site.rawValue }
}

/// The search for a new home, from the new queen being raised to lift-off.
struct HouseHunt: Codable, Equatable {
    var startedAt: Date
    var sites: [SiteOffer]
    /// The site the player is sending scouts to.
    var favorite: HomeSite?
    /// Game days on which the player's action sent scouts out.
    var votedDays: [String] = []
    /// Days up to and including this one have been counted (votes or drift).
    var settledThrough: String
    /// The first site to reach a quorum. The swarm can lift off once this is set.
    var winner: HomeSite?
    /// When the quorum was reached.
    var decidedAt: Date?

    func scouts(at site: HomeSite) -> Int { sites.first { $0.site == site }?.scouts ?? 0 }
}

/// A hive left behind by a swarm. It looks after itself and sends honey.
struct DaughterColony: Codable, Equatable, Identifiable {
    var id = UUID()
    var name: String
    /// Where it lives (nil for the very first hive, which had no chosen site).
    var site: HomeSite?
    /// The game day the swarm left it.
    var leftOn: String
    /// Bees it had when the swarm left.
    var bees: Int
    /// Days it had been the player's hive.
    var daysLived: Int
}

struct SwarmState: Codable, Equatable {
    /// How many times the hive has swarmed.
    var generation = 0
    /// The homes moved to, oldest first. The last one is where the hive lives now.
    var homes: [HomeSite] = []
    var daughters: [DaughterColony] = []
    /// Daughter colonies' honey has been paid up to this moment.
    var daughtersPaidTo: Date?
    /// Honey the daughters have sent since the swarm state began.
    var daughterHoneySent: Double = 0
    var hunt: HouseHunt?
    /// When the present hive was founded (nil for the first hive: see `GameState.createdAt`).
    var hiveStartedAt: Date?
    /// Set at lift-off and cleared when the player has seen the new home's welcome.
    var arrival: SwarmArrival?
}

/// What the swarm brought to its new home, for the welcome screen.
struct SwarmArrival: Codable, Equatable {
    var site: HomeSite
    var bees: Int
    var honey: Double
    var daughter: String
    var at: Date
}

extension Balance {
    // MARK: Swarming

    /// The hive counts as full when it holds this share of the bees it has room for.
    static let swarmBeeShare = 0.8
    /// Royal jelly to raise the new queen.
    static let queenJelly = 3
    static let sitesOffered = 3
    /// Scouts that must gather at one site before the swarm will go there.
    static let quorum = 15
    /// Scouts sent to the favourite on a day with a deliberate action...
    static let scoutsPerActionDay = 3
    /// ...plus this many when the day's vigor is Thriving or better.
    static let scoutsVigorBonus = 1
    /// Scouts that wander to a rival site on a day with no action.
    static let scoutsDriftPerIdleDay = 2
    /// Honey each daughter colony sends in a day.
    static let daughterHoneyPerDay: Double = 20
    /// The swarm fills up on honey before leaving: this share of the stores, up to `carriedHoneyMax`.
    static let carriedHoneyShare = 0.10
    static let carriedHoneyMax: Double = 300
}

/// Where the hive is on the way to a swarm.
enum SwarmPhase: Equatable {
    /// Not full yet.
    case growing
    /// Full: a new queen can be raised.
    case fever
    /// Scouts are out; no site has a quorum yet.
    case hunting
    /// A site has a quorum; the swarm can leave when the player says so.
    case ready(HomeSite)
}

extension GameState {

    // MARK: Perks

    /// How many of the hive's homes, past and present, carry `perk`. Perks last and add up.
    func perkCount(_ perk: SwarmPerk) -> Int { (swarm?.homes ?? []).filter { $0.perk == perk }.count }

    /// The multiplier the hive's homes give for `perk` (1 when there is none).
    func swarmBoost(_ perk: SwarmPerk) -> Double { 1 + perk.share * Double(perkCount(perk)) }

    /// The home the hive lives in now (nil for the first hive).
    var home: HomeSite? { swarm?.homes.last }
    var generation: Int { swarm?.generation ?? 0 }
    var daughters: [DaughterColony] { swarm?.daughters ?? [] }
    /// Honey arriving from daughter colonies each day.
    var daughterHoneyPerDay: Double { Double(daughters.count) * Balance.daughterHoneyPerDay }
    /// When the hive the player sees now was founded.
    var hiveStartedAt: Date { swarm?.hiveStartedAt ?? createdAt }

    // MARK: Fever

    /// What still stands between the hive and swarm fever.
    struct SwarmNeeds: Equatable {
        var chamberLevel: Int
        var chamberNeeded: Int
        var bees: Int
        var beesNeeded: Int
        var isMet: Bool { chamberLevel >= chamberNeeded && bees >= beesNeeded }
    }

    var swarmNeeds: SwarmNeeds {
        SwarmNeeds(chamberLevel: level(.queensChamber), chamberNeeded: Balance.maxLevel,
                   bees: bees, beesNeeded: Int((Double(beeCap) * Balance.swarmBeeShare).rounded(.up)))
    }

    var swarmPhase: SwarmPhase {
        if let hunt = swarm?.hunt {
            if let winner = hunt.winner { return .ready(winner) }
            return .hunting
        }
        return introDone && !swarmHeld && swarmNeeds.isMet ? .fever : .growing
    }

    /// True while something else has the player's attention and the swarm should not be offered.
    var swarmHeld: Bool { firstWeekActive }

    enum SwarmBlock: Equatable {
        case notFull
        case needsJelly(short: Int)
        case alreadyHunting
        case noHunt
        case notOffered
        case decided
        case noQuorum
    }

    func raiseQueenBlock() -> SwarmBlock? {
        if swarm?.hunt != nil { return .alreadyHunting }
        guard swarmPhase == .fever else { return .notFull }
        if royalJelly < Balance.queenJelly { return .needsJelly(short: Balance.queenJelly - royalJelly) }
        return nil
    }

    /// The sites the scouts will propose for the next swarm. Known before the queen is raised.
    var sitesOnOffer: [HomeSite] {
        GameState.proposeSites(generation: generation, livedIn: swarm?.homes ?? [],
                               seed: UInt64(abs(createdAt.timeIntervalSince1970.rounded())))
    }

    /// Raises a new queen and sends the scouts out. Costs royal jelly. Call `advance(to:)` first.
    @discardableResult
    mutating func raiseQueen(now: Date, calendar: Calendar = .current) -> SwarmBlock? {
        if let block = raiseQueenBlock() { return block }
        royalJelly -= Balance.queenJelly
        let sites = sitesOnOffer
        var s = swarm ?? SwarmState()
        s.hunt = HouseHunt(startedAt: now, sites: sites.map { SiteOffer(site: $0) },
                           settledThrough: GameState.day(of: now, calendar: calendar))
        swarm = s
        discover("behavior-swarm", now: now)
        discover("behavior-house-hunting", now: now)
        return nil
    }

    /// The sites the scouts propose: ones the hive has not lived in yet, while there are enough.
    /// The same hive always gets the same offer for a given swarm.
    static func proposeSites(generation: Int, livedIn: [HomeSite], seed: UInt64) -> [HomeSite] {
        var state = seed &+ UInt64(generation + 1) &* 0x9E3779B97F4A7C15
        func next() -> Int {
            state = state &* 6364136223846793005 &+ 1442695040888963407
            return Int(state >> 33)
        }
        var fresh = HomeSite.allCases.filter { !livedIn.contains($0) }
        var seen = HomeSite.allCases.filter { livedIn.contains($0) }
        var out: [HomeSite] = []
        while out.count < Balance.sitesOffered {
            if !fresh.isEmpty {
                out.append(fresh.remove(at: next() % fresh.count))
            } else if !seen.isEmpty {
                out.append(seen.remove(at: next() % seen.count))
            } else {
                break
            }
        }
        return out
    }

    // MARK: House hunting

    /// Points the scouts at a site. Scouts already gathered elsewhere stay where they are.
    @discardableResult
    mutating func favor(_ site: HomeSite, now: Date, calendar: Calendar = .current) -> SwarmBlock? {
        guard var s = swarm, var hunt = s.hunt else { return .noHunt }
        if hunt.winner != nil { return .decided }
        guard hunt.sites.contains(where: { $0.site == site }) else { return .notOffered }
        let first = hunt.favorite == nil
        hunt.favorite = site
        s.hunt = hunt
        swarm = s
        // Picking a favourite for the first time on a day already acted on sends that day's scouts.
        let today = GameState.day(of: now, calendar: calendar)
        if first, streak.lastActionDay == today { sendSwarmScouts(now: now, calendar: calendar) }
        return nil
    }

    /// How many scouts today's action sends (more on a Thriving or Peak day).
    func scoutsForAction(at now: Date, calendar: Calendar = .current) -> Int {
        let today = GameState.day(of: now, calendar: calendar)
        let rested = vigor.map { $0.day == today && $0.level >= .thriving } ?? false
        return Balance.scoutsPerActionDay + (rested ? Balance.scoutsVigorBonus : 0)
    }

    /// Today's deliberate action sends scouts to the favourite site, once a day.
    /// Called from `markAction`.
    mutating func sendSwarmScouts(now: Date, calendar: Calendar = .current) {
        guard var s = swarm, var hunt = s.hunt, hunt.winner == nil, let favorite = hunt.favorite else { return }
        let today = GameState.day(of: now, calendar: calendar)
        guard !hunt.votedDays.contains(today), let i = hunt.sites.firstIndex(where: { $0.site == favorite }) else { return }
        hunt.votedDays.append(today)
        hunt.sites[i].scouts += scoutsForAction(at: now, calendar: calendar)
        GameState.decide(&hunt, at: now)
        s.hunt = hunt
        swarm = s
    }

    private static func decide(_ hunt: inout HouseHunt, at now: Date) {
        guard hunt.winner == nil,
              let top = hunt.sites.filter({ $0.scouts >= Balance.quorum }).max(by: { $0.scouts < $1.scouts }) else { return }
        hunt.winner = top.site
        hunt.decidedAt = now
    }

    /// Keeps the swarm up to date: daughters' honey arrives, and days that ended with no action
    /// let scouts drift to a rival site. Called at the end of `advance(to:)` with the moment the
    /// hive was at before.
    mutating func settleSwarm(from before: Date, now: Date, calendar: Calendar = .current) {
        guard var s = swarm else { return }

        // Daughter colonies send honey, as far as the stores have room.
        if !s.daughters.isEmpty {
            let since = s.daughtersPaidTo ?? before
            let days = max(0, now.timeIntervalSince(since)) / 86400
            let sent = max(0, min(days * Double(s.daughters.count) * Balance.daughterHoneyPerDay, honeyCap - honey))
            honey += sent
            s.daughterHoneySent += sent
        }
        s.daughtersPaidTo = now

        if var hunt = s.hunt, hunt.winner == nil {
            let today = GameState.day(of: now, calendar: calendar)
            let behind = GameState.days(from: hunt.settledThrough, to: today, calendar: calendar)
            if behind > 1 {
                // Every whole day between the last counted one and today.
                for back in stride(from: behind - 1, to: 0, by: -1) where hunt.winner == nil {
                    let day = GameState.day(of: now.addingTimeInterval(-Double(back) * 86400), calendar: calendar)
                    if !hunt.votedDays.contains(day), !swarmPaused(on: day) { GameState.drift(&hunt) }
                    GameState.decide(&hunt, at: now)
                }
            }
            if behind > 0 {
                hunt.settledThrough = GameState.day(of: now.addingTimeInterval(-86400), calendar: calendar)
                // The day the hunt began is not held against the player.
                if GameState.days(from: hunt.settledThrough, to: GameState.day(of: hunt.startedAt, calendar: calendar), calendar: calendar) > 0 {
                    hunt.settledThrough = GameState.day(of: hunt.startedAt, calendar: calendar)
                }
            }
            s.hunt = hunt
        }
        swarm = s
    }

    /// Days on which the house hunt stands still. Winter mode stops the whole clock instead and
    /// calls `thawSwarm` on waking, so nothing needs this yet.
    func swarmPaused(on day: String) -> Bool { false }

    /// Moves the swarm's saved dates forward after a pause (winter mode), so the frozen days
    /// count neither as idle days for the scouts nor as honey from the daughters.
    mutating func thawSwarm(seconds: TimeInterval, days: Int, calendar: Calendar = .current) {
        guard var s = swarm else { return }
        func later(_ day: String) -> String {
            let p = day.split(separator: "-").compactMap { Int($0) }
            guard p.count == 3, let d = calendar.date(from: DateComponents(year: p[0], month: p[1], day: p[2], hour: 12)),
                  let moved = calendar.date(byAdding: .day, value: days, to: d) else { return day }
            let c = calendar.dateComponents([.year, .month, .day], from: moved)
            return String(format: "%04d-%02d-%02d", c.year ?? 0, c.month ?? 0, c.day ?? 0)
        }
        s.daughtersPaidTo = s.daughtersPaidTo?.addingTimeInterval(seconds)
        if var hunt = s.hunt {
            hunt.startedAt = hunt.startedAt.addingTimeInterval(seconds)
            hunt.decidedAt = hunt.decidedAt?.addingTimeInterval(seconds)
            hunt.settledThrough = later(hunt.settledThrough)
            hunt.votedDays = hunt.votedDays.map(later)
            s.hunt = hunt
        }
        swarm = s
    }

    /// With nobody steering, a few scouts wander to the best-liked site that is not the favourite.
    private static func drift(_ hunt: inout HouseHunt) {
        let rivals = hunt.sites.indices.filter { hunt.sites[$0].site != hunt.favorite }
        guard let i = rivals.max(by: { a, b in
            // Most scouts wins; ties go to the earlier site.
            hunt.sites[a].scouts != hunt.sites[b].scouts ? hunt.sites[a].scouts < hunt.sites[b].scouts : a > b
        }) else { return }
        hunt.sites[i].scouts += Balance.scoutsDriftPerIdleDay
    }

    // MARK: Lift-off

    /// What the swarm would take along and leave behind if it left now.
    struct SwarmPlan: Equatable {
        var site: HomeSite
        var beesGoing: Int
        var beesStaying: Int
        var honeyCarried: Double
        var honeyPerDay: Double
    }

    var swarmPlan: SwarmPlan? {
        guard case .ready(let site) = swarmPhase else { return nil }
        let going = max(Balance.startingBees, min(bees / 2, Balance.beeCap(nurseryLevel: 0)))
        let carried = min(Balance.carriedHoneyMax, (honey * Balance.carriedHoneyShare).rounded(.down))
        return SwarmPlan(site: site, beesGoing: going, beesStaying: max(0, bees - going), honeyCarried: carried,
                         honeyPerDay: Double(daughters.count + 1) * Balance.daughterHoneyPerDay)
    }

    /// What a new hive at `site` is called when the player types no name: "Hollow Oak Hive",
    /// or "Hollow Oak Hive 2" when a hive of that name is already there.
    func defaultHiveName(at site: HomeSite) -> String {
        let base = "\(site.name) Hive"
        let taken = Set(daughters.map(\.name) + [hiveName].compactMap { $0 })
        var name = base
        var n = 2
        while taken.contains(name) {
            name = "\(base) \(n)"
            n += 1
        }
        return name
    }

    /// The swarm leaves. The old hive becomes a daughter colony and the player starts a new,
    /// small hive at the winning site. Tasks, habits, the journal, the streak, royal jelly, the
    /// meadow and the field guide all come along. Call `advance(to:)` first.
    @discardableResult
    mutating func liftOff(newName: String? = nil, now: Date, calendar: Calendar = .current) -> SwarmBlock? {
        guard var s = swarm, s.hunt != nil else { return .noHunt }
        guard let plan = swarmPlan else { return .noQuorum }
        let today = GameState.day(of: now, calendar: calendar)
        let trimmed = (newName ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        // Worked out before anything changes, so it differs from the old hive's name too.
        let nextName = trimmed.isEmpty ? defaultHiveName(at: plan.site) : String(trimmed.prefix(24))
        let oldName = hiveName ?? (s.generation == 0 ? "First hive" : "Hive \(s.generation + 1)")
        let lived = GameState.days(from: GameState.day(of: hiveStartedAt, calendar: calendar), to: today, calendar: calendar)
        s.daughters.append(DaughterColony(name: oldName, site: s.homes.last, leftOn: today, bees: plan.beesStaying,
                                          daysLived: max(0, lived)))
        s.generation += 1
        s.homes.append(plan.site)
        s.hunt = nil
        s.hiveStartedAt = now
        s.daughtersPaidTo = now
        s.arrival = SwarmArrival(site: plan.site, bees: plan.beesGoing, honey: Balance.startingHoney + plan.honeyCarried,
                                 daughter: oldName, at: now)
        swarm = s
        startFresh(bees: plan.beesGoing, honey: Balance.startingHoney + plan.honeyCarried, now: now)
        hiveName = nextName
        return nil
    }

    /// Empties the comb back to a new hive's four chambers. Only what stands on the comb and
    /// what is stored in it is reset; every other field of the save is left exactly as it was,
    /// so the player's tasks, journal, streak and collections (and anything added to the save
    /// later) carry over.
    mutating func startFresh(bees newBees: Int, honey newHoney: Double, now: Date) {
        placed = Balance.startingStructures
        obstacles = Balance.startingObstacles
        layRocks()
        builds = []
        clears = nil
        levels = [:]
        nectar = 0
        nectarWaiting = 0
        ripeHoney = nil
        pollenWaiting = nil
        pollen = 0
        broodProgress = 0
        bees = newBees
        // The swarm is a mix of ages, like a hive's first bees.
        beeCohorts = nil
        retiredSinceReport = nil
        lastNight = nil
        honey = min(newHoney, honeyCap)
        // Wasps on their way to the old hive do not follow the swarm.
        if var w = week, w.raid != nil {
            w.raid = nil
            w.raidSettled = true
            week = w
        }
        // The new hive is past the intro, whatever state the old one was saved in.
        if let i = intro, !i.done { intro = IntroProgress(step: i.step, done: true) }
    }

    mutating func markArrivalSeen() {
        guard swarm?.arrival != nil else { return }
        swarm?.arrival = nil
    }

    // MARK: Debug

    /// Debug builds only: a hive that is full, with royal jelly for the queen.
    mutating func debugSwarmFever(now: Date) {
        guard var list = placed else { return }
        for i in list.indices where list[i].kind == .queensChamber { list[i].level = Balance.maxLevel }
        if !list.contains(where: { $0.kind == .broodNursery }), let spot = suggestedSpot(for: .broodNursery) {
            list.append(Structure(kind: .broodNursery, level: 1, at: spot))
        }
        placed = list
        bees = max(bees, beeCap)
        royalJelly = max(royalJelly, Balance.queenJelly)
        if intro?.done == false { intro = IntroProgress(step: 0, done: true) }
    }

    /// Debug builds only: the favourite (or the first site) reaches its quorum at once.
    mutating func debugSwarmQuorum(now: Date) {
        guard var s = swarm, var hunt = s.hunt, hunt.winner == nil, !hunt.sites.isEmpty else { return }
        let i = hunt.sites.firstIndex { $0.site == hunt.favorite } ?? 0
        hunt.sites[i].scouts = max(hunt.sites[i].scouts, Balance.quorum)
        GameState.decide(&hunt, at: now)
        s.hunt = hunt
        swarm = s
    }
}
