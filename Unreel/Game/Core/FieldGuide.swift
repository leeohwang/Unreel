import Foundation

/// The field guide: one short real fact for every role, chamber, behavior and flower the
/// player meets. Entries unlock as they come up in play. Other parts of the game unlock
/// an entry by its id with `discover(_:now:)`.
enum FieldGuide {
    enum Category: String, CaseIterable {
        case role, life, hive, behavior, flower

        var title: String {
            switch self {
            case .role: return "Roles"
            case .life: return "A bee's life"
            case .hive: return "The hive"
            case .behavior: return "Behavior"
            case .flower: return "Flowers"
            }
        }
    }

    struct Entry: Identifiable, Equatable {
        let id: String
        let category: Category
        let title: String
        let fact: String
    }

    static func entry(_ id: String) -> Entry? { byID[id] }
    static func entries(in category: Category) -> [Entry] { all.filter { $0.category == category } }

    private static let byID: [String: Entry] = Dictionary(uniqueKeysWithValues: all.map { ($0.id, $0) })

    private static func e(_ id: String, _ category: Category, _ title: String, _ fact: String) -> Entry {
        Entry(id: id, category: category, title: title, fact: fact)
    }

    static let all: [Entry] = [
        // Roles
        e("role-queen", .role, "Queen", "The queen is the only bee that lays eggs. At her summer peak she can lay well over a thousand a day."),
        e("role-nurse", .role, "Nurse", "Young workers make brood food in glands in their heads and feed it to the larvae around the clock."),
        e("role-builder", .role, "Builder", "Wax comes out as tiny flakes from eight glands under a worker's abdomen. She chews each flake soft before shaping it."),
        e("role-receiver", .role, "Receiver", "A forager hands her nectar mouth to mouth to a receiver bee, who carries it up into the comb."),
        e("role-fanner", .role, "Fanner", "Fanners line up and beat their wings to pull air through the hive. It cools the brood and dries nectar into honey."),
        e("role-guard", .role, "Guard", "Guards stand at the entrance and check arriving bees by smell. Only a small share of workers ever take the job."),
        e("role-undertaker", .role, "Undertaker", "Undertaker bees carry the dead out of the hive and drop them well away from it."),
        e("role-forager", .role, "Forager", "A forager makes about ten trips a day, usually within three kilometers of home."),
        e("role-scout", .role, "Scout", "Scouts search for new flowers on their own instead of following a dance. Only a minority of foragers scout."),
        e("role-drone", .role, "Drone", "Drones are the hive's males. They have no sting, gather no food, and their huge eyes are for spotting a queen in flight."),

        // A bee's life
        e("life-egg", .life, "Egg to bee", "A worker takes about 21 days to grow up: 3 as an egg, about 6 as a larva, and 12 sealed inside her cell."),
        e("life-first-job", .life, "First job", "A new worker starts by cleaning cells, often beginning with the one she hatched from."),
        e("life-ladder", .life, "Jobs change with age", "A worker's job follows her age: nursing first, then building, handling nectar, guarding, and foraging from about three weeks old."),
        e("life-flexible", .life, "A flexible schedule", "The schedule bends. If a hive loses its foragers, young bees start flying early, and foragers can go back to nursing."),
        e("life-orientation", .life, "Learning the way home", "Before her first foraging trip, a bee makes short flights around the hive to learn what home looks like."),
        e("life-span", .life, "Short summer lives", "Summer workers live two to six weeks. Bees raised in autumn can live through the whole winter."),

        // The hive
        e("hive-comb", .hive, "Honeycomb", "Hexagons hold the most honey for the least wax. Each cell tilts slightly upward so nothing runs out."),
        e("hive-queensChamber", .hive, "Queen's Chamber", "A ring of attendants feeds and grooms the queen. They pick up her scent and pass it on through the hive."),
        e("hive-broodNursery", .hive, "Brood Nursery", "Bees hold the brood nest at 34 to 36 °C, warming it with their flight muscles and cooling it by fanning."),
        e("hive-nectarCells", .hive, "Nectar Cells", "Fresh nectar is mostly water. Bees spread it thin across many cells so it dries faster."),
        e("hive-ripeningGallery", .hive, "Ripening Gallery", "Nectar becomes honey once its water drops below about 18 percent. After that it keeps for years."),
        e("hive-honeyStores", .hive, "Honey Stores", "When honey is ripe, bees seal the cell with a wax cap to keep moisture out."),
        e("hive-waxWorks", .hive, "Wax Works", "Bees have to eat honey to make wax, several kilos of honey for every kilo of wax."),
        e("hive-pollenPantry", .hive, "Pollen Pantry", "Bees pack pollen into cells with a little nectar. It ferments into bee bread, the hive's protein."),
        e("hive-guardPost", .hive, "Guard Post", "A hive keeps its entrance small, because a small door is easier to defend."),
        e("hive-wall", .hive, "Propolis Wall", "Propolis is tree resin that bees collect to seal cracks and narrow the entrance. It also slows the growth of microbes."),

        // Behavior
        e("behavior-waggle", .behavior, "Waggle dance", "The angle of a waggle run from straight up matches the angle of the flowers from the sun. The longer the waggle, the farther the flowers."),
        e("behavior-round-dance", .behavior, "Round dance", "For flowers close to home, a forager dances in tight circles. It tells the others to look nearby."),
        e("behavior-tremble", .behavior, "Tremble dance", "A forager who cannot find a receiver for her nectar starts a trembling dance. It calls more bees to receiving."),
        e("behavior-shake", .behavior, "Shaking signal", "One bee grabs another and shakes her for a second or two. It is a signal to get ready for more work."),
        e("behavior-trophallaxis", .behavior, "Sharing food", "Bees pass food mouth to mouth all day. It moves both food and news through the whole hive."),
        e("behavior-constancy", .behavior, "One flower at a time", "A forager usually keeps to one kind of flower per trip, which is what makes bees such good pollinators."),
        e("behavior-pollen-baskets", .behavior, "Pollen baskets", "Foragers carry pollen home packed into baskets on their back legs."),
        e("behavior-ripening", .behavior, "Making honey", "Receivers fold nectar in and out on their tongues to evaporate water, and fanners finish the drying."),
        e("behavior-festooning", .behavior, "Festooning", "Builders hang together in chains, leg to leg, while they make wax and build comb."),
        e("behavior-sleep", .behavior, "Bees sleep", "A sleeping forager goes still and her antennae droop. Foragers sleep mostly at night."),
        e("behavior-round-the-clock", .behavior, "The night shift", "Young hive bees have no day and night rhythm. They work and nap around the clock, while foragers keep a daily schedule."),
        e("behavior-sleep-dance", .behavior, "Tired dancers", "Bees kept awake at night dance less precisely the next day, so their directions are harder to follow."),
        e("behavior-queen-scent", .behavior, "The queen's scent", "The queen's scent tells every worker she is there. If it fades, the hive notices within hours."),
        e("behavior-royal-jelly", .behavior, "Royal jelly", "Every larva gets royal jelly for about three days. A larva fed on it the whole time becomes a queen."),
        e("behavior-water", .behavior, "Air conditioning", "On hot days foragers bring water home. Bees spread it over the comb and fan, and the hive cools as it evaporates."),
        e("behavior-stores", .behavior, "Living on stores", "A colony gets through winter on the honey it stored in summer."),
        e("behavior-memory", .behavior, "A good memory", "Bees learn colors and scents, and even the time of day a flower offers its nectar."),
        e("behavior-guarding", .behavior, "Checking at the door", "Guards let home bees in and turn strangers away. When nectar is scarce they get much stricter."),
        e("behavior-raid", .behavior, "Wasp raids", "Wasps raid hives for honey and brood in late summer, when their own colonies are at their largest."),
        e("behavior-robbing", .behavior, "Robber bees", "When flowers are scarce, bees from a strong hive will rob a weak one of its honey."),
        e("behavior-propolis", .behavior, "Sealed in resin", "An intruder too big to carry out, such as a mouse, gets sealed in propolis where it lies."),
        e("behavior-winter-cluster", .behavior, "Winter cluster", "In winter the bees form a tight ball around the queen and shiver their flight muscles to keep it warm."),
        e("behavior-swarm", .behavior, "Swarming", "A colony reproduces by swarming. The old queen leaves with about half the bees to found a new home."),
        e("behavior-house-hunting", .behavior, "House hunting", "A swarm's scouts dance for the homes they have found. When enough scouts gather at one site, the swarm moves there."),

        // Flowers
        e("flower-dandelion", .flower, "Dandelion", "One of the first big meals of spring, in flower when little else is."),
        e("flower-clover", .flower, "White clover", "A classic honey plant. Its nectar makes a mild, pale honey."),
        e("flower-apple", .flower, "Apple blossom", "Most apple varieties need pollen from a different variety, carried by bees, to set fruit."),
        e("flower-phacelia", .flower, "Phacelia", "Farmers sow phacelia just for bees. Its pollen is a dusky blue."),
        e("flower-borage", .flower, "Borage", "Borage refills its nectar quickly after a visit, so bees come back again and again."),
        e("flower-linden", .flower, "Linden", "A linden tree flowers for only about two weeks, and bees work it from dawn to dusk."),
        e("flower-blackberry", .flower, "Blackberry", "Bramble flowers keep opening for weeks, a steady supply through the summer."),
        e("flower-lavender", .flower, "Lavender", "Lavender blooms for weeks in midsummer and draws honeybees and bumblebees alike."),
        e("flower-thyme", .flower, "Thyme", "Thyme honey has been prized since ancient Greece, where Mount Hymettus was famous for it."),
        e("flower-sunflower", .flower, "Sunflower", "A sunflower head is hundreds of tiny flowers that open ring by ring from the outside in."),
        e("flower-heather", .flower, "Heather", "Heather honey is so thick that it sets like jelly in the comb and turns liquid when stirred."),
        e("flower-goldenrod", .flower, "Goldenrod", "In North America, goldenrod is the last big harvest before winter."),
        // Plants that only come up as a month's bloom (Seasons.swift).
        e("flower-snowdrop", .flower, "Snowdrop", "Snowdrops open while snow is still on the ground. On a mild winter day, bees fly out to them for the first fresh pollen of the year."),
        e("flower-crocus", .flower, "Crocus", "Crocus flowers close at night and in the cold, and open again in the sun, when bees crowd in for pollen."),
        e("flower-willow", .flower, "Willow", "Willow catkins are among the most important early foods of the year, rich in both pollen and nectar."),
        e("flower-ivy", .flower, "Ivy", "Ivy flowers in autumn, when almost nothing else does. Its honey sets hard in the comb within days."),
        e("flower-mahonia", .flower, "Mahonia", "Mahonia flowers from late autumn through winter, a rare meal for bees that fly on mild days."),
        e("flower-hellebore", .flower, "Hellebore", "Hellebores flower in the depth of winter and offer nectar whenever a warm spell lets bees fly."),
    ]
}

extension GameState {
    func hasDiscovered(_ id: String) -> Bool { fieldGuide?[id] != nil }
    var discoveredCount: Int { (fieldGuide ?? [:]).keys.filter { FieldGuide.entry($0) != nil }.count }
    /// Entries the player has met but not opened yet.
    var unreadGuideIDs: Set<String> {
        Set((fieldGuide ?? [:]).keys.filter { FieldGuide.entry($0) != nil }).subtracting(fieldGuideRead ?? [])
    }

    /// Unlocks a field guide entry. Returns true the first time. Unknown ids are ignored.
    @discardableResult
    mutating func discover(_ id: String, now: Date) -> Bool {
        guard FieldGuide.entry(id) != nil, fieldGuide?[id] == nil else { return false }
        fieldGuide = (fieldGuide ?? [:]).merging([id: now]) { old, _ in old }
        return true
    }

    mutating func markGuideRead(_ ids: [String]) {
        let fresh = ids.filter { !(fieldGuideRead ?? []).contains($0) }
        if !fresh.isEmpty { fieldGuideRead = (fieldGuideRead ?? []) + fresh }
    }

    /// Unlocks whatever the hive shows right now. Called at the end of `advance(to:)`.
    mutating func sweepFieldGuide(now: Date, calendar: Calendar = .current) {
        var ids: [String] = ["role-queen", "hive-comb", "life-ladder"]
        let roster = roster(at: now, calendar: calendar)
        for role in BeeRole.allCases where roster.count(role) > 0 { ids.append(role.guideID) }
        for s in structures where s.level > 0 && s.kind != .decoration { ids.append("hive-" + s.kind.rawValue) }

        let ages = beeAges(at: now, calendar: calendar)
        let foragerAge = Balance.roleLadder.last?.fromDay ?? 21
        if ages.contains(where: { $0.age == 0 }), beeCohorts != nil, tally.beesHatched > 0 { ids += ["life-egg", "life-first-job"] }
        if ages.contains(where: { $0.age >= foragerAge }) { ids.append("life-orientation") }
        if roster.count(.forager) > ages.filter({ $0.age >= foragerAge }).reduce(0, { $0 + $1.count }) { ids.append("life-flexible") }
        if (retiredSinceReport ?? 0) > 0 { ids.append("life-span") }

        // The meadow and the week's raid (Meadow.swift, Week.swift).
        if let meadow {
            for patch in meadow.patches where patch.isFound { ids.append(patch.flower.guideID) }
            if meadow.scouts.values.contains(where: { $0.dancesRead > 0 }) { ids.append("behavior-waggle") }
        }
        if week?.lastRaid != nil { ids.append("behavior-raid") }

        if !trips.isEmpty { ids.append("behavior-constancy") }
        if nectar > 0 { ids.append("behavior-trophallaxis") }
        if nectarWaiting > 0.5 { ids.append("behavior-tremble") }
        if tally.honeyRipened > 0 { ids.append("behavior-ripening") }
        if pollen > 0 { ids.append("behavior-pollen-baskets") }
        if !builds.isEmpty { ids.append("behavior-festooning") }
        if inBedSince != nil { ids.append("behavior-sleep") }
        if nightShift != nil { ids.append("behavior-round-the-clock") }
        if let vigor, vigor.level >= .thriving { ids.append("behavior-sleep-dance") }
        if level(.queensChamber) >= 2 { ids.append("behavior-queen-scent") }
        if level(.queensChamber) >= Balance.fannerChamberLevel { ids.append("behavior-water") }
        if royalJelly > 0 { ids.append("behavior-royal-jelly") }
        if tally.reservesUsed > 0 { ids.append("behavior-stores") }
        if streak.count >= 7 { ids.append("behavior-memory") }
        for id in ids where fieldGuide?[id] == nil { discover(id, now: now) }
    }
}
