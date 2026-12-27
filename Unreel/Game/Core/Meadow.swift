import Foundation

// The meadow around the hive: flower patches, the scouts who find them, and the
// waggle dances the player reads. Everything saved here hangs off `GameState.meadow`,
// which is optional, so hives saved before the meadow existed still load.

extension Balance {
    /// A correct dance read adds this share of the trip's nectar.
    static let danceBonusShare = 0.25
    /// Flower patches in the meadow, and how many are known on the first day.
    static let meadowPatches = 12
    static let meadowKnownAtStart = 3
    /// Patches lie between these distances from the hive, in metres.
    static let patchDistance: ClosedRange<Double> = 300...3000
    /// Out of 100 trips, about this many find a patch nobody has danced for yet.
    static let newPatchChance = 25
    /// Dances nobody has read yet. The oldest is dropped when another scout comes home.
    static let maxOpenDances = 4
    /// A real waggle run lasts about 0.75 seconds for each kilometre flown.
    static let waggleSecondsPerKm = 0.75
    static let minWaggleSeconds = 0.3

    /// How far each waggle run strays from the true direction, in degrees. Tired bees
    /// dance less precisely, so a better night gives a straighter dance. Nil is a day with no
    /// sleep reading yet.
    static func danceWobble(_ level: VigorLevel?) -> Double {
        switch level {
        case .peak: return 2
        case .thriving: return 5
        case .steady, nil: return 10
        case .resting: return 18
        }
    }
}

/// The flowers of the meadow. The raw values match the field guide's entries ("flower-clover").
enum Flower: String, Codable, CaseIterable {
    case dandelion, clover, lavender, sunflower, borage, heather
    case goldenrod, linden, apple, blackberry, phacelia, thyme

    var name: String {
        switch self {
        case .apple: return "Apple blossom"
        default: return rawValue.prefix(1).uppercased() + rawValue.dropFirst()
        }
    }

    /// The field guide entry this flower unlocks.
    var guideID: String { "flower-\(rawValue)" }
}

/// A patch of flowers. `bearing` is degrees clockwise from north, as on a compass.
struct FlowerPatch: Codable, Identifiable, Equatable {
    var id = UUID()
    var flower: Flower
    var bearing: Double
    /// Metres from the hive.
    var distance: Double
    /// Nil until a scout has danced for it. Unknown patches are not drawn on the map.
    var foundAt: Date?
    var foundBy: String?
    var visits = 0
    var nectar: Double = 0

    var isFound: Bool { foundAt != nil }
    /// "southeast"
    var direction: String { Compass.word(for: bearing) }
    /// How long one waggle run for this patch lasts.
    var waggleSeconds: Double { max(Balance.minWaggleSeconds, distance / 1000 * Balance.waggleSecondsPerKm) }
}

enum Compass {
    static let words = ["north", "northeast", "east", "southeast", "south", "southwest", "west", "northwest"]

    static func word(for bearing: Double) -> String {
        words[Int((normalize(bearing) + 22.5) / 45) % 8]
    }

    /// Into 0..<360.
    static func normalize(_ degrees: Double) -> Double {
        let d = degrees.truncatingRemainder(dividingBy: 360)
        return d < 0 ? d + 360 : d
    }

    /// The smaller angle between two bearings, 0...180.
    static func gap(_ a: Double, _ b: Double) -> Double {
        let d = abs(normalize(a) - normalize(b))
        return min(d, 360 - d)
    }
}

/// Where the sun stands, as a compass bearing. A simple clock model: east at 6 am, south at
/// noon, west at 6 pm. Bees keep track of the sun the same way when they can't see it.
enum Sun {
    static func bearing(at date: Date, calendar: Calendar = .current) -> Double {
        let c = calendar.dateComponents([.hour, .minute], from: date)
        return Compass.normalize((Double(c.hour ?? 12) + Double(c.minute ?? 0) / 60) * 15)
    }
}

/// A scout as a character. Who she is never changes; what she has done is in `ScoutRecord`.
struct ScoutProfile: Equatable, Identifiable {
    var name: String
    var trait: String
    var favorite: Flower
    /// How fast she dances next to an average scout.
    var tempo: Double

    var id: String { name }

    static let all: [ScoutProfile] = [
        ScoutProfile(name: "Juniper", trait: "Up before the dew dries", favorite: .clover, tempo: 1.0),
        ScoutProfile(name: "Clover", trait: "Never flies past a lawn", favorite: .dandelion, tempo: 0.9),
        ScoutProfile(name: "Sage", trait: "Checks every patch twice", favorite: .thyme, tempo: 0.8),
        ScoutProfile(name: "Poppy", trait: "Dances like the floor is hot", favorite: .sunflower, tempo: 1.3),
        ScoutProfile(name: "Linden", trait: "Flies the long way home", favorite: .linden, tempo: 0.85),
        ScoutProfile(name: "Aster", trait: "Works latest into autumn", favorite: .goldenrod, tempo: 1.0),
        ScoutProfile(name: "Tansy", trait: "Fears no weather", favorite: .heather, tempo: 1.15),
        ScoutProfile(name: "Bramble", trait: "Knows every hedge", favorite: .blackberry, tempo: 1.1),
        ScoutProfile(name: "Yarrow", trait: "Goes farther than anyone", favorite: .phacelia, tempo: 0.95),
        ScoutProfile(name: "Hazel", trait: "First to the orchard", favorite: .apple, tempo: 1.05),
    ]

    static func named(_ name: String) -> ScoutProfile {
        all.first { $0.name == name } ?? ScoutProfile(name: name, trait: "", favorite: .clover, tempo: 1)
    }
}

/// What one scout has done for this hive.
struct ScoutRecord: Codable, Equatable {
    var trips = 0
    var patchesFound = 0
    var dancesRead = 0
    var readRight = 0
    var nectar: Double = 0
}

/// A scout dancing on the floor by the gate, waiting to be read. The trip's nectar is already
/// in the hive; reading the dance right adds `bonus` on top, and not reading it costs nothing.
struct Dance: Codable, Identifiable, Equatable {
    var id = UUID()
    var scout: String
    /// The patch she is dancing for.
    var patchID: UUID
    /// The patches offered on the map: hers and two others.
    var choices: [UUID]
    var nectar: Double
    var bonus: Double
    /// Where the sun stood when she came home. Straight up on the comb means toward the sun.
    var sunBearing: Double
    /// How far each run strays, in degrees.
    var wobble: Double
    var startedAt: Date
    /// She stops at the end of the game day.
    var expiresAt: Date
    var taskTitle: String
    /// She found this patch on this trip.
    var isNewPatch = false
}

struct Meadow: Codable, Equatable {
    var patches: [FlowerPatch]
    var dances: [Dance] = []
    var scouts: [String: ScoutRecord] = [:]

    func patch(_ id: UUID) -> FlowerPatch? { patches.first { $0.id == id } }
    var found: [FlowerPatch] { patches.filter(\.isFound) }

    /// A meadow for a new hive. The same seed always gives the same meadow.
    /// One patch lies in each twelfth of the compass, so no two are close together.
    init(seed: UInt64, now: Date) {
        var rng = SplitMix(seed: seed)
        let count = Balance.meadowPatches
        var flowers = Flower.allCases
        var rings = Array(0..<count)
        for i in stride(from: count - 1, to: 0, by: -1) {
            flowers.swapAt(i, rng.below(i + 1))
            rings.swapAt(i, rng.below(i + 1))
        }
        let sector = 360.0 / Double(count)
        let span = Balance.patchDistance.upperBound - Balance.patchDistance.lowerBound
        let turn = rng.unit() * sector
        var list: [FlowerPatch] = []
        for i in 0..<count {
            let bearing = Compass.normalize(turn + Double(i) * sector + (rng.unit() - 0.5) * sector * 0.6)
            let distance = Balance.patchDistance.lowerBound + span * (Double(rings[i]) + rng.unit() * 0.6) / Double(count)
            // Ids come from the seed too, so the meadow is the same before it is first saved.
            list.append(FlowerPatch(id: rng.uuid(), flower: flowers[i % flowers.count], bearing: bearing,
                                    distance: (distance / 10).rounded() * 10))
        }
        // The patches known from the start are spread evenly around the hive.
        let step = count / Balance.meadowKnownAtStart
        let first = rng.below(step)
        for k in 0..<Balance.meadowKnownAtStart { list[first + k * step].foundAt = now }
        patches = list
    }
}

/// A small random number generator with a seed, so a meadow can be made the same way twice.
struct SplitMix {
    var state: UInt64
    init(seed: UInt64) { state = seed }

    mutating func next() -> UInt64 {
        state &+= 0x9E3779B97F4A7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58476D1CE4E5B9
        z = (z ^ (z >> 27)) &* 0x94D049BB133111EB
        return z ^ (z >> 31)
    }
    mutating func uuid() -> UUID {
        var bytes: [UInt8] = []
        for word in [next(), next()] { for shift in stride(from: 0, to: 64, by: 8) { bytes.append(UInt8((word >> UInt64(shift)) & 0xFF)) } }
        return UUID(uuid: (bytes[0], bytes[1], bytes[2], bytes[3], bytes[4], bytes[5], bytes[6], bytes[7],
                           bytes[8], bytes[9], bytes[10], bytes[11], bytes[12], bytes[13], bytes[14], bytes[15]))
    }
    /// 0..<n
    mutating func below(_ n: Int) -> Int { n <= 1 ? 0 : Int(next() % UInt64(n)) }
    /// 0..<1
    mutating func unit() -> Double { Double(next() >> 11) / Double(1 << 53) }
}

extension GameState {

    // MARK: The meadow

    /// The meadow, made on first use from the day the hive was founded.
    var meadowNow: Meadow {
        meadow ?? Meadow(seed: UInt64(abs(createdAt.timeIntervalSince1970.rounded())), now: createdAt)
    }

    private mutating func withMeadow<T>(_ body: (inout Meadow) -> T) -> T {
        var m = meadowNow
        let result = body(&m)
        meadow = m
        return result
    }

    /// The scouts this hive has, in the order they joined. Every hive has its first scout;
    /// more come as bees grow old enough to scout (Roles.swift).
    var scouts: [ScoutProfile] {
        let count = min(ScoutProfile.all.count, max(1, scoutBees))
        return Array(ScoutProfile.all.prefix(count))
    }

    func record(of scout: String) -> ScoutRecord { meadow?.scouts[scout] ?? ScoutRecord() }

    // MARK: Trips

    /// Where a scout leads the foragers. Sometimes it is a patch nobody has danced for yet;
    /// otherwise a known one, her favourite flower twice as likely as the others. `roll` is for tests.
    mutating func pickPatch(for scout: String, roll: Int? = nil) -> UUID? {
        withMeadow { m in
            let roll = abs(roll ?? Int.random(in: 0..<100_000))
            let unknown = m.patches.filter { !$0.isFound }
            if !unknown.isEmpty, roll % 100 < Balance.newPatchChance {
                // The nearer patches are found first.
                let near = unknown.sorted { $0.distance < $1.distance }.prefix(3)
                return near[near.startIndex + (roll / 100) % near.count].id
            }
            let favorite = ScoutProfile.named(scout).favorite
            var pool: [UUID] = []
            for patch in m.found { pool.append(patch.id); if patch.flower == favorite { pool.append(patch.id) } }
            return pool.isEmpty ? m.patches.first?.id : pool[(roll / 100) % pool.count]
        }
    }

    /// Called when foragers land. The scout starts dancing for her patch, and a patch
    /// nobody knew goes on the map. During the intro there is no dancing yet.
    mutating func scoutCameHome(_ trip: ForagerTrip, calendar: Calendar = .current) {
        // Nor before the first week has shown the dance.
        guard introDone, unlocked(.dance) else { return }
        let patchID = trip.patchID ?? pickPatch(for: trip.scout)
        let level = vigor.flatMap { $0.day == GameState.day(of: trip.returnsAt, calendar: calendar) ? $0.level : nil }
        let wobble = Balance.danceWobble(level)
        let sun = Sun.bearing(at: trip.returnsAt, calendar: calendar)
        let end = GameState.dayEnd(of: trip.returnsAt, calendar: calendar)
        withMeadow { m in
            guard let patchID, let i = m.patches.firstIndex(where: { $0.id == patchID }) else { return }
            var record = m.scouts[trip.scout] ?? ScoutRecord()
            let isNew = !m.patches[i].isFound
            if isNew {
                m.patches[i].foundAt = trip.returnsAt
                m.patches[i].foundBy = trip.scout
                record.patchesFound += 1
            }
            m.patches[i].visits += 1
            m.patches[i].nectar += trip.nectar
            record.trips += 1
            record.nectar += trip.nectar
            m.scouts[trip.scout] = record

            m.dances.removeAll { $0.expiresAt <= trip.returnsAt }
            m.dances.append(Dance(scout: trip.scout, patchID: patchID,
                                  choices: GameState.choices(for: m.patches[i], in: m, wobble: wobble),
                                  nectar: trip.nectar, bonus: (trip.nectar * Balance.danceBonusShare).rounded(),
                                  sunBearing: sun, wobble: wobble, startedAt: trip.returnsAt, expiresAt: end,
                                  taskTitle: trip.taskTitle, isNewPatch: isNew))
            if m.dances.count > Balance.maxOpenDances { m.dances.removeFirst(m.dances.count - Balance.maxOpenDances) }
        }
    }

    /// The true patch and two others, in map order. The others are ones a careful reader can
    /// tell apart: well off in direction, or failing that, much nearer or farther.
    static func choices(for truth: FlowerPatch, in meadow: Meadow, wobble: Double) -> [UUID] {
        func apart(_ p: FlowerPatch) -> Double {
            let far = max(p.distance, truth.distance) / max(1, min(p.distance, truth.distance))
            // A patch twice as far is as easy to tell apart as one 60 degrees off.
            return Compass.gap(p.bearing, truth.bearing) + (far - 1) * 60
        }
        let others = meadow.found.filter { $0.id != truth.id }
        let clear = others.filter { Compass.gap($0.bearing, truth.bearing) >= 2 * wobble + 25 }
        var rng = SplitMix(seed: UInt64(truncatingIfNeeded: truth.id.hashValue) ^ UInt64(truth.visits))
        var picked: [FlowerPatch] = []
        var pool = clear
        while picked.count < 2, !pool.isEmpty { picked.append(pool.remove(at: rng.below(pool.count))) }
        if picked.count < 2 {
            let rest = others.filter { o in !picked.contains { $0.id == o.id } }.sorted { apart($0) > apart($1) }
            picked.append(contentsOf: rest.prefix(2 - picked.count))
        }
        return ([truth] + picked).sorted { $0.bearing < $1.bearing }.map(\.id)
    }

    // MARK: Reading a dance

    /// The dances still going on.
    func openDances(now: Date) -> [Dance] { (meadow?.dances ?? []).filter { $0.expiresAt > now } }

    enum DanceRead: Equatable {
        case right(bonus: Double)
        /// Wrong patch. `answer` is the one she meant.
        case wrong(answer: UUID)
        /// She has stopped dancing.
        case gone
    }

    /// The player taps a patch for a dance. Right adds the bonus nectar. Right or wrong, reading
    /// a dance is a deliberate action, so it keeps the streak, and the dance is over.
    @discardableResult
    mutating func readDance(_ id: UUID, pick: UUID, now: Date, calendar: Calendar = .current) -> DanceRead {
        guard let dance = openDances(now: now).first(where: { $0.id == id }) else {
            endDance(id)
            return .gone
        }
        let right = pick == dance.patchID
        withMeadow { m in
            m.dances.removeAll { $0.id == id || $0.expiresAt <= now }
            var record = m.scouts[dance.scout] ?? ScoutRecord()
            record.dancesRead += 1
            if right { record.readRight += 1 }
            m.scouts[dance.scout] = record
        }
        markAction(now: now, calendar: calendar)
        earnPetals(.dance, now: now, calendar: calendar)
        guard right else { return .wrong(answer: dance.patchID) }
        let total = nectar + nectarWaiting + dance.bonus
        nectar = min(nectarCap, total)
        nectarWaiting = max(0, total - nectar)
        return .right(bonus: dance.bonus)
    }

    /// Lets a dance go unread. Nothing is lost: the trip's nectar is already home.
    mutating func endDance(_ id: UUID) {
        guard meadow?.dances.contains(where: { $0.id == id }) == true else { return }
        withMeadow { $0.dances.removeAll { $0.id == id } }
    }

    // MARK: Trembling

    /// Why foragers can't unload.
    enum TrembleCause: Equatable {
        /// The honey stores are full, so ripe honey can't be carried out of the cells.
        case honeyFull
        /// Ripe honey is taking up the cells and is waiting to be collected.
        case honeyWaiting
        /// Nectar comes in faster than the receivers ripen it.
        case cellsFull
    }

    /// Set while foragers stand trembling at the gate with nectar they can't put down.
    var trembleCause: TrembleCause? {
        guard foragersWaiting else { return nil }
        guard waiting(.honey) >= 1 else { return .cellsFull }
        return storesFull(for: .honey) ? .honeyFull : .honeyWaiting
    }

    /// When foragers now out will come home to full cells, if nothing changes before then.
    /// Nil if they will all fit, or if foragers are trembling already.
    func trembleStart(after now: Date, calendar: Calendar = .current) -> (at: Date, cause: TrembleCause)? {
        guard !foragersWaiting else { return nil }
        var ahead = self
        for landing in trips.map(\.returnsAt).filter({ $0 > now }).sorted() {
            ahead.advance(to: landing, calendar: calendar)
            if let cause = ahead.trembleCause { return (landing, cause) }
        }
        return nil
    }
}
