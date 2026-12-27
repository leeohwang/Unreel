import XCTest
@testable import NectarCore

/// Swarming: fever, the house hunt, lift-off and what lasts afterwards.
final class SwarmTests: XCTestCase {
    var cal: Calendar = {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "America/Los_Angeles")!
        return c
    }()

    func at(_ day: Int, _ hour: Int, _ minute: Int = 0) -> Date {
        cal.date(from: DateComponents(year: 2027, month: 3, day: day, hour: hour, minute: minute))!
    }

    /// A grown hive: Queen's Chamber and nursery at the top level, full of bees, with royal jelly.
    func fullHive() -> GameState {
        var s = GameState(now: cal.date(from: DateComponents(year: 2027, month: 1, day: 4, hour: 9))!)
        s.setIntro(step: 0, done: true)
        var list = s.structures
        for i in list.indices { list[i].level = Balance.maxLevel }
        list.append(Structure(kind: .broodNursery, level: Balance.maxLevel, at: Hex(2, 2)))
        list.append(Structure(kind: .ripeningGallery, level: Balance.maxLevel, at: Hex(-2, -3)))
        s.placed = list
        s.bees = s.beeCap
        s.honey = 2000
        s.royalJelly = 5
        s.advance(to: at(1, 9), calendar: cal)
        s.bees = s.beeCap
        return s
    }

    /// One deliberate action on `day`.
    func act(_ s: inout GameState, day: Int, hour: Int = 10) {
        s.advance(to: at(day, hour), calendar: cal)
        s.markAction(now: at(day, hour), calendar: cal)
    }

    func hunting() -> GameState {
        var s = fullHive()
        XCTAssertNil(s.raiseQueen(now: at(1, 9), calendar: cal))
        return s
    }

    func testFeverNeedsAFullHive() {
        var s = GameState(now: at(1, 9))
        s.setIntro(step: 0, done: true)
        XCTAssertEqual(s.swarmPhase, .growing)
        XCTAssertEqual(s.raiseQueenBlock(), .notFull)
        XCTAssertFalse(s.swarmNeeds.isMet)

        var full = fullHive()
        XCTAssertEqual(full.swarmPhase, .fever)
        full.bees = full.swarmNeeds.beesNeeded - 1
        XCTAssertEqual(full.swarmPhase, .growing)
    }

    func testRaisingAQueenCostsJellyAndOffersThreeSites() {
        var s = fullHive()
        s.royalJelly = Balance.queenJelly - 1
        XCTAssertEqual(s.raiseQueen(now: at(1, 9), calendar: cal), .needsJelly(short: 1))
        s.royalJelly = Balance.queenJelly + 1
        XCTAssertNil(s.raiseQueen(now: at(1, 9), calendar: cal))
        XCTAssertEqual(s.royalJelly, 1)
        XCTAssertEqual(s.swarmPhase, .hunting)
        XCTAssertEqual(Set(s.swarm!.hunt!.sites.map(\.site)).count, Balance.sitesOffered)
        XCTAssertEqual(s.raiseQueen(now: at(1, 9), calendar: cal), .alreadyHunting)
        XCTAssertTrue(s.hasDiscovered("behavior-swarm"))
        XCTAssertTrue(s.hasDiscovered("behavior-house-hunting"))
    }

    func testOffersSkipHomesAlreadyLivedIn() {
        let lived: [HomeSite] = [.hollowOak, .cloverBank, .stoneWall]
        let sites = GameState.proposeSites(generation: 3, livedIn: lived, seed: 42)
        XCTAssertEqual(Set(sites), Set(HomeSite.allCases).subtracting(lived))
        // With fewer new sites than offers, old ones fill the gap.
        let most = GameState.proposeSites(generation: 5, livedIn: Array(HomeSite.allCases.dropLast()), seed: 42)
        XCTAssertEqual(most.count, Balance.sitesOffered)
        XCTAssertEqual(most.first, HomeSite.allCases.last)
        XCTAssertEqual(GameState.proposeSites(generation: 1, livedIn: [], seed: 7), GameState.proposeSites(generation: 1, livedIn: [], seed: 7))
    }

    func testActionDaysSendScoutsToTheFavouriteOnceADay() {
        var s = hunting()
        let site = s.swarm!.hunt!.sites[1].site
        XCTAssertNil(s.favor(site, now: at(1, 9), calendar: cal))
        act(&s, day: 1)
        XCTAssertEqual(s.swarm!.hunt!.scouts(at: site), Balance.scoutsPerActionDay)
        s.sendSwarmScouts(now: at(1, 15), calendar: cal)
        XCTAssertEqual(s.swarm!.hunt!.scouts(at: site), Balance.scoutsPerActionDay)
        act(&s, day: 2)
        XCTAssertEqual(s.swarm!.hunt!.scouts(at: site), 2 * Balance.scoutsPerActionDay)
    }

    func testPickingAFavouriteAfterTodaysActionStillCounts() {
        var s = hunting()
        act(&s, day: 1)
        let site = s.swarm!.hunt!.sites[0].site
        s.favor(site, now: at(1, 11), calendar: cal)
        XCTAssertEqual(s.swarm!.hunt!.scouts(at: site), Balance.scoutsPerActionDay)
        // Changing your mind the same day sends no second group.
        let other = s.swarm!.hunt!.sites[2].site
        s.favor(other, now: at(1, 12), calendar: cal)
        XCTAssertEqual(s.swarm!.hunt!.scouts(at: other), 0)
        XCTAssertEqual(s.swarm!.hunt!.scouts(at: site), Balance.scoutsPerActionDay)
    }

    func testAThrivingDaySendsAnExtraScout() {
        var s = hunting()
        let site = s.swarm!.hunt!.sites[0].site
        s.favor(site, now: at(1, 9), calendar: cal)
        s.vigor = Vigor(level: .thriving, day: GameState.day(of: at(1, 10), calendar: cal), score: 85)
        act(&s, day: 1)
        XCTAssertEqual(s.swarm!.hunt!.scouts(at: site), Balance.scoutsPerActionDay + Balance.scoutsVigorBonus)
    }

    func testIdleDaysLetScoutsDriftToARival() {
        var s = hunting()
        let sites = s.swarm!.hunt!.sites.map(\.site)
        s.favor(sites[0], now: at(1, 9), calendar: cal)
        act(&s, day: 1)
        // Days 2 and 3 pass with nothing done.
        s.advance(to: at(4, 9), calendar: cal)
        let hunt = s.swarm!.hunt!
        XCTAssertEqual(hunt.scouts(at: sites[0]), Balance.scoutsPerActionDay)
        XCTAssertEqual(hunt.scouts(at: sites[1]), 2 * Balance.scoutsDriftPerIdleDay)
        XCTAssertEqual(hunt.scouts(at: sites[2]), 0)
        // Opening the app again the same day changes nothing more.
        s.advance(to: at(4, 20), calendar: cal)
        XCTAssertEqual(s.swarm!.hunt!, hunt)
    }

    func testTheDayTheHuntBeginsAndTodayAreNeverIdle() {
        var s = hunting()
        s.favor(s.swarm!.hunt!.sites[0].site, now: at(1, 9), calendar: cal)
        s.advance(to: at(2, 23), calendar: cal)
        XCTAssertEqual(s.swarm!.hunt!.sites.map(\.scouts), [0, 0, 0])
        s.advance(to: at(3, 9), calendar: cal)
        XCTAssertEqual(s.swarm!.hunt!.sites.map(\.scouts), [0, Balance.scoutsDriftPerIdleDay, 0])
    }

    func testQuorumDecidesAndThenNothingMoves() {
        var s = hunting()
        let site = s.swarm!.hunt!.sites[2].site
        s.favor(site, now: at(1, 9), calendar: cal)
        var day = 1
        while s.swarm!.hunt!.winner == nil, day < 20 {
            act(&s, day: day)
            day += 1
        }
        XCTAssertEqual(day - 1, Balance.quorum / Balance.scoutsPerActionDay)
        XCTAssertEqual(s.swarmPhase, .ready(site))
        XCTAssertEqual(s.favor(s.swarm!.hunt!.sites[0].site, now: at(day, 9), calendar: cal), .decided)
        // Waiting does not undo the decision.
        s.advance(to: at(day + 5, 9), calendar: cal)
        XCTAssertEqual(s.swarmPhase, .ready(site))
        XCTAssertEqual(s.swarm!.hunt!.sites.map(\.scouts).reduce(0, +), Balance.quorum)
    }

    func testNeglectCanHandTheSwarmToARival() {
        var s = hunting()
        let sites = s.swarm!.hunt!.sites.map(\.site)
        s.favor(sites[0], now: at(1, 9), calendar: cal)
        s.honey = 10_000
        s.advance(to: at(12, 9), calendar: cal)
        XCTAssertEqual(s.swarmPhase, .ready(sites[1]))
    }

    func readyToGo(_ pick: Int = 0) -> (GameState, HomeSite, Int) {
        var s = hunting()
        let site = s.swarm!.hunt!.sites[pick].site
        s.favor(site, now: at(1, 9), calendar: cal)
        var day = 1
        while s.swarm!.hunt!.winner == nil { act(&s, day: day); day += 1 }
        return (s, site, day)
    }

    func testLiftOffNeedsAQuorum() {
        var s = fullHive()
        XCTAssertEqual(s.liftOff(now: at(1, 9), calendar: cal), .noHunt)
        s.raiseQueen(now: at(1, 9), calendar: cal)
        XCTAssertEqual(s.liftOff(now: at(1, 9), calendar: cal), .noQuorum)
        XCTAssertNil(s.swarmPlan)
    }

    func testLiftOffStartsASmallHiveAndKeepsThePlayersThings() {
        var (s, site, day) = readyToGo()
        s.hiveName = "Maple"
        s.addTask(title: "Read", repeats: true, now: at(day, 9), calendar: cal)
        s.journal.append(JournalEntry(day: "2027-03-01", wentWell: "a", gotInTheWay: "b", sealedAt: at(1, 21)))
        s.discover("flower-clover", now: at(day, 9))
        s.builds.append(Build(structureID: s.structures[1].id, kind: s.structures[1].kind, toLevel: 5, startedAt: at(day, 9), totalWork: 100, remainingWork: 100))
        s.honey = 2000
        s.nectar = 80
        s.pollen = 40
        let before = s
        let plan = s.swarmPlan!
        XCTAssertEqual(plan.beesGoing, Balance.beeCap(nurseryLevel: 0))
        XCTAssertEqual(plan.honeyCarried, 200)

        XCTAssertNil(s.liftOff(newName: "  Willow ", now: at(day, 10), calendar: cal))

        // The comb is new.
        XCTAssertEqual(s.structures.map(\.kind), Balance.startingStructures.map(\.kind))
        XCTAssertEqual(s.level(.queensChamber), 1)
        XCTAssertTrue(s.builds.isEmpty)
        XCTAssertEqual(s.obstacles?.count, Balance.startingObstacles.count + Balance.rockCount + Balance.ruinPlaces.count)
        XCTAssertEqual(s.bees, plan.beesGoing)
        XCTAssertEqual(s.cohorts(at: at(day, 10), calendar: cal).reduce(0) { $0 + $1.count }, s.bees)
        XCTAssertEqual(s.honey, Balance.startingHoney + 200)
        XCTAssertEqual(s.nectar, 0)
        XCTAssertEqual(s.pollen, 0)
        XCTAssertEqual(s.hiveName, "Willow")
        XCTAssertTrue(s.introDone)
        XCTAssertEqual(s.swarmPhase, .growing)

        // The player's own things are untouched.
        XCTAssertEqual(s.tasks, before.tasks)
        XCTAssertEqual(s.habits, before.habits)
        XCTAssertEqual(s.journal, before.journal)
        XCTAssertEqual(s.streak, before.streak)
        XCTAssertEqual(s.royalJelly, before.royalJelly)
        XCTAssertEqual(s.fieldGuide, before.fieldGuide)
        XCTAssertEqual(s.meadow, before.meadow)
        XCTAssertEqual(s.targets, before.targets)
        XCTAssertEqual(s.createdAt, before.createdAt)

        // What the swarm leaves and gains.
        XCTAssertEqual(s.generation, 1)
        XCTAssertEqual(s.home, site)
        XCTAssertEqual(s.daughters.map(\.name), ["Maple"])
        XCTAssertEqual(s.daughters[0].bees, before.bees - plan.beesGoing)
        XCTAssertEqual(s.swarm?.arrival?.site, site)
        XCTAssertEqual(s.hiveStartedAt, at(day, 10))
        s.markArrivalSeen()
        XCTAssertNil(s.swarm?.arrival)
    }

    func testAnUnnamedHiveIsNamedAfterItsSite() {
        var (s, site, day) = readyToGo()
        s.hiveName = "Maple"
        XCTAssertNil(s.liftOff(newName: "   ", now: at(day, 10), calendar: cal))
        XCTAssertEqual(s.hiveName, "\(site.name) Hive")
        XCTAssertEqual(s.daughters.map(\.name), ["Maple"])
        XCTAssertEqual(s.swarm?.arrival?.daughter, "Maple")
        // A second hive at the same place gets a name of its own.
        XCTAssertEqual(s.defaultHiveName(at: site), "\(site.name) Hive 2")
    }

    func testTheSitesOnOfferAreTheOnesTheHuntGets() {
        var s = fullHive()
        let offered = s.sitesOnOffer
        XCTAssertNil(s.raiseQueen(now: at(1, 9), calendar: cal))
        XCTAssertEqual(s.swarm!.hunt!.sites.map(\.site), offered)
    }

    func testThePerkLastsAndStacks() {
        var s = GameState(now: at(1, 9))
        XCTAssertEqual(s.swarmBoost(.ripening), 1)
        let cap = s.honeyCap
        s.swarm = SwarmState(generation: 3, homes: [.hollowOak, .cedarLoft, .hollowOak])
        XCTAssertEqual(s.swarmBoost(.ripening), 1.5)
        XCTAssertEqual(s.swarmBoost(.building), 1)
        XCTAssertEqual(s.honeyCap, cap * 1.25)
        XCTAssertEqual(s.home, .hollowOak)
    }

    func testRipeningPerkMakesHoneyFaster() {
        func ripened(_ homes: [HomeSite]) -> Double {
            var s = GameState(now: at(1, 9))
            s.setIntro(step: 0, done: true)
            if !homes.isEmpty { s.swarm = SwarmState(generation: homes.count, homes: homes) }
            s.nectar = 100
            s.honey = 0
            s.advance(to: at(1, 10), calendar: cal)
            return s.honey
        }
        XCTAssertEqual(ripened([.hollowOak]), ripened([]) * 1.25, accuracy: 0.01)
    }

    func testNectarPerkPaysMorePerTask() {
        func pay(_ homes: [HomeSite]) -> Double {
            var s = GameState(now: at(1, 9))
            s.setIntro(step: 0, done: true)
            s.bees = 0
            if !homes.isEmpty { s.swarm = SwarmState(generation: 1, homes: homes) }
            let t = s.addTask(title: "Walk", now: at(1, 9), calendar: cal)
            s.advance(to: at(1, 10), calendar: cal)
            guard case .sent(let trip) = s.tick(t.id, now: at(1, 10), tripMinutes: 20, calendar: cal) else { return -1 }
            return trip.nectar
        }
        XCTAssertEqual(pay([.cloverBank]), (pay([]) * 1.1).rounded())
    }

    func testDaughtersSendHoneyEveryDay() {
        var (s, _, day) = readyToGo()
        act(&s, day: day)
        s.liftOff(now: at(day, 10), calendar: cal)
        let start = s.honey
        // An action each day, so no honey goes to saving the streak.
        act(&s, day: day + 1)
        XCTAssertEqual(s.honey - start, Balance.daughterHoneyPerDay, accuracy: 0.01)
        XCTAssertEqual(s.daughterHoneyPerDay, Balance.daughterHoneyPerDay)
        // Never past what the stores hold.
        s.honey = s.honeyCap - 1
        act(&s, day: day + 2)
        XCTAssertEqual(s.honey, s.honeyCap, accuracy: 0.01)
    }

    func testWaspsDoNotFollowTheSwarm() {
        var (s, _, day) = readyToGo()
        var w = s.week ?? WeekState(start: "2027-03-01")
        w.raid = WaspRaid(sightedAt: at(day, 9), landsAt: at(day + 2, 17), wasps: 6)
        w.raidSettled = false
        s.week = w
        s.liftOff(now: at(day, 10), calendar: cal)
        XCTAssertNil(s.week?.raid)
        XCTAssertEqual(s.week?.raidSettled, true)
    }

    func testASecondSwarmOffersNewSites() {
        var (s, first, day) = readyToGo(1)
        s.liftOff(now: at(day, 10), calendar: cal)
        s.debugSwarmFever(now: at(day, 10))
        s.royalJelly = Balance.queenJelly
        XCTAssertEqual(s.swarmPhase, .fever)
        XCTAssertNil(s.raiseQueen(now: at(day, 11), calendar: cal))
        XCTAssertFalse(s.swarm!.hunt!.sites.map(\.site).contains(first))
        s.debugSwarmQuorum(now: at(day, 11))
        XCTAssertNil(s.liftOff(now: at(day, 12), calendar: cal))
        XCTAssertEqual(s.generation, 2)
        XCTAssertEqual(s.daughters.count, 2)
        XCTAssertEqual(s.daughterHoneyPerDay, 2 * Balance.daughterHoneyPerDay)
    }

    func testAPauseDoesNotCountAgainstTheHunt() {
        var s = hunting()
        s.favor(s.swarm!.hunt!.sites[0].site, now: at(1, 9), calendar: cal)
        act(&s, day: 1)
        let hunt = s.swarm!.hunt!
        // Ten days frozen: the clock did not move, then the dates are shifted.
        s.clock = at(11, 10)
        s.streak.lastActionDay = GameState.day(of: at(11, 10), calendar: cal)
        s.thawSwarm(seconds: 10 * 86400, days: 10, calendar: cal)
        s.advance(to: at(11, 12), calendar: cal)
        XCTAssertEqual(s.swarm!.hunt!.sites, hunt.sites)
        XCTAssertEqual(s.swarm!.hunt!.votedDays, ["2027-03-11"])
    }

    func testOldSaveLoadsWithoutASwarm() throws {
        var s = hunting()
        s.favor(s.swarm!.hunt!.sites[0].site, now: at(1, 9), calendar: cal)
        var json = try JSONSerialization.jsonObject(with: JSONEncoder().encode(s)) as! [String: Any]
        XCTAssertNotNil(json["swarm"])
        json["swarm"] = nil
        let old = try JSONDecoder().decode(GameState.self, from: JSONSerialization.data(withJSONObject: json))
        XCTAssertNil(old.swarm)
        XCTAssertEqual(old.swarmBoost(.nectar), 1)
        XCTAssertEqual(try JSONDecoder().decode(GameState.self, from: JSONEncoder().encode(s)), s)
    }
}
