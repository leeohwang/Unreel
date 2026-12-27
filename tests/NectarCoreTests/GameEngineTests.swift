import XCTest
@testable import NectarCore

final class GameEngineTests: XCTestCase {
    var cal: Calendar = {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "America/Los_Angeles")!
        return c
    }()

    func at(_ day: Int, _ hour: Int, _ minute: Int = 0) -> Date {
        cal.date(from: DateComponents(year: 2027, month: 1, day: day, hour: hour, minute: minute))!
    }

    func testDayStartsAtFour() {
        XCTAssertEqual(GameState.day(of: at(5, 3, 59), calendar: cal), "2027-01-04")
        XCTAssertEqual(GameState.day(of: at(5, 4, 0), calendar: cal), "2027-01-05")
        XCTAssertEqual(GameState.dayEnd(of: at(5, 12), calendar: cal), at(6, 4))
        XCTAssertEqual(GameState.days(from: "2027-01-30", to: "2027-02-02", calendar: cal), 3)
    }

    func id(_ s: GameState, _ kind: StructureKind) -> UUID { s.structures.first { $0.kind == kind }!.id }

    func testFirstBuildsAndChamberGate() {
        var s = GameState(now: at(5, 9))
        XCTAssertEqual(s.upgradeBlock(id(s, .queensChamber)), .needs([.broodNursery: 1, .ripeningGallery: 1]))
        let spot = s.suggestedSpot(for: .broodNursery)!
        XCTAssertNil(s.place(.broodNursery, at: spot, now: at(5, 9)))
        XCTAssertEqual(s.honey, 80)
        XCTAssertEqual(s.level(.broodNursery), 0)
        XCTAssertEqual(s.placeBlock(.ripeningGallery), .noFreeBuilders)
        let events = s.advance(to: at(5, 9, 2), calendar: cal)
        XCTAssertEqual(events, [.buildFinished(.broodNursery, level: 1)])
        XCTAssertEqual(s.level(.broodNursery), 1)
        XCTAssertNil(s.place(.ripeningGallery, at: s.suggestedSpot(for: .ripeningGallery)!, now: at(5, 9, 2)))
        s.advance(to: at(5, 9, 6), calendar: cal)
        XCTAssertEqual(s.level(.ripeningGallery), 1)
        // Other structures can't pass the chamber's level.
        XCTAssertEqual(s.upgradeBlock(id(s, .honeyStores)), .needsChamber(level: 2))
        if case .notEnoughHoney = s.upgradeBlock(id(s, .queensChamber)) {} else { XCTFail("expected honey block") }
    }

    func testPlacementFitsMovesAndLimits() {
        var s = GameState(now: at(5, 9))
        s.honey = 500
        // Starting chambers and the legacy places don't overlap.
        var seen = Set<Hex>()
        for st in s.structures { for c in st.cells { XCTAssertTrue(seen.insert(c).inserted) } }
        var legacy = Set<Hex>()
        for (kind, at) in Balance.legacyPlaces {
            for c in Balance.footprint(kind) { XCTAssertTrue(legacy.insert(c + at).inserted, "\(kind)") }
        }
        // On a chamber, off the comb, on the gate: no.
        XCTAssertFalse(s.fits(.guardPost, at: .zero))
        XCTAssertFalse(s.fits(.guardPost, at: Hex(12, 0)))
        XCTAssertFalse(s.fits(.guardPost, at: Balance.gate))
        XCTAssertTrue(s.fits(.wall, at: Hex(12, 0)))
        XCTAssertEqual(s.place(.guardPost, at: .zero, now: at(5, 9)), .doesNotFit)
        XCTAssertEqual(s.honey, 500)
        // A suggested spot fits and leaves the neighbours a cell of room.
        let spot = s.suggestedSpot(for: .guardPost)!
        XCTAssertTrue(s.fits(.guardPost, at: spot))
        XCTAssertNil(s.place(.guardPost, at: spot, now: at(5, 9), work: 5))
        XCTAssertEqual(s.honey, 460)
        let post = id(s, .guardPost)
        // Only one guard post at chamber level 1.
        XCTAssertEqual(s.placeBlock(.guardPost), .atLimit(count: 1, nextAt: 3))
        XCTAssertEqual(s.placeBlock(.pollenPantry), .atLimit(count: 0, nextAt: 3))
        // Moving is free, works mid-build, and a chamber may stay where it is.
        XCTAssertTrue(s.move(post, to: spot))
        XCTAssertFalse(s.move(post, to: .zero))
        XCTAssertTrue(s.move(post, to: Hex(1, 3)))
        XCTAssertEqual(s.structure(post)?.at, Hex(1, 3))
        s.advance(to: at(5, 9, 1), calendar: cal)
        XCTAssertEqual(s.structure(post)?.level, 1)
        XCTAssertEqual(s.guardStrength, 1)
        // Decorations are instant, and half the honey comes back when one is removed.
        XCTAssertNil(s.place(.decoration, at: Hex(2, -4), variant: 2, now: at(5, 9, 1)))
        let flower = id(s, .decoration)
        XCTAssertEqual(s.structure(flower)?.level, 1)
        XCTAssertTrue(s.builds.isEmpty)
        let before = s.honey
        XCTAssertTrue(s.remove(flower))
        XCTAssertEqual(s.honey, before + 7.5)
        XCTAssertFalse(s.remove(post))
        // Walls need chamber level 3.
        XCTAssertEqual(s.placeBlock(.wall), .atLimit(count: 0, nextAt: 3))
    }

    func testNothingIsSuggestedBehindTheQueensChamber() {
        var s = GameState(now: at(5, 9))
        XCTAssertTrue(s.isBehindQueensChamber(Hex(1, -2)))
        XCTAssertFalse(s.isBehindQueensChamber(Hex(-1, 2)))
        for level in 1...5 {
            let queen = s.placed!.firstIndex { $0.kind == .queensChamber }!
            s.placed![queen].level = level
            for kind in StructureKind.allCases where kind != .queensChamber {
                let spot = s.suggestedSpot(for: kind)!
                XCTAssertTrue(s.fits(kind, at: spot))
                XCTAssertFalse(Balance.footprint(kind).contains { s.isBehindQueensChamber($0 + spot) }, "\(kind) at level \(level)")
            }
        }
    }

    func testSeveralStoresAddUpAndClearing() {
        var s = GameState(now: at(5, 9))
        s.honey = 400
        var list = s.placed!
        list[0].level = 3
        list.append(Structure(kind: .honeyStores, level: 2, at: Hex(6, 0)))
        list.append(Structure(kind: .pollenPantry, level: 1, at: Hex(6, 3)))
        s.placed = list
        XCTAssertEqual(s.honeyCap, 1500)
        XCTAssertEqual(s.pollenCap, 60 + 120)
        XCTAssertEqual(s.level(.honeyStores), 2)
        // Clearing a twig takes a builder team and pays pollen.
        XCTAssertEqual(s.obstacles?.count, Balance.startingObstacleCount + Balance.rockCount + Balance.ruinPlaces.count)
        XCTAssertTrue(s.obstacles!.filter { $0.look < 3 }.allSatisfy { $0.at.distance(to: .zero) >= Balance.obstacleInnerRing })
        let twig = s.obstacles![0]
        XCTAssertFalse(s.fits(.wall, at: twig.at))
        XCTAssertNil(s.clear(twig.id))
        XCTAssertEqual(s.freeBuilderTeams, 0)
        XCTAssertEqual(s.clear(s.obstacles![1].id), .noFreeBuilders)
        let events = s.advance(to: at(5, 9, 2), calendar: cal)
        XCTAssertEqual(events, [.cleared(pollen: 5)])
        XCTAssertEqual(s.obstacles?.count, Balance.startingObstacleCount + Balance.rockCount + Balance.ruinPlaces.count - 1)
        XCTAssertTrue(s.fits(.wall, at: twig.at))
        XCTAssertEqual(s.freeBuilderTeams, 1)
    }

    func testOldSaveLoadsWithItsChambersPlaced() throws {
        // A save from the first version: levels per kind, no places, a build under way.
        let old = """
        {"schema":1,"createdAt":0,"clock":0,"nectar":12,"nectarWaiting":0,"honey":300,"pollen":4,"royalJelly":2,"bees":14,
         "broodProgress":0,"levels":["queensChamber",2,"nectarCells",1,"honeyStores",2,"waxWorks",1,"broodNursery",1],
         "builds":[{"id":"7B1F7E0C-6C55-4C8B-9C0E-5C1B8E0F3A11","kind":"ripeningGallery","toLevel":1,"startedAt":0,"totalWork":180,"remainingWork":90}],
         "trips":[],"tasks":[],"habits":[],"journal":[],
         "targets":{"bedtimeMinutes":1380,"wakeMinutes":420,"goalHours":8,"stepGoal":8000},
         "thrivingRun":0,"bedOnTime":false,"streak":{"count":3,"best":3,"milestonesPaid":[1,3]},
         "tally":{"honeyRipened":0,"pollenEarned":0,"beesHatched":0,"buildsFinished":[],"reservesUsed":0,"streakLost":false}}
        """
        var s = try JSONDecoder().decode(GameState.self, from: Data(old.utf8))
        XCTAssertTrue(s.introDone)
        s.migrate()
        XCTAssertEqual(s.level(.queensChamber), 2)
        XCTAssertEqual(s.level(.honeyStores), 2)
        XCTAssertEqual(s.level(.broodNursery), 1)
        XCTAssertEqual(s.honey, 300)
        XCTAssertEqual(s.streak.count, 3)
        XCTAssertEqual(s.structures.count, 6)
        // The build that was under way finishes on its chamber.
        XCTAssertEqual(s.level(.ripeningGallery), 0)
        s.advance(to: Date(timeIntervalSinceReferenceDate: 200), calendar: cal)
        XCTAssertEqual(s.level(.ripeningGallery), 1)
        let again = try JSONDecoder().decode(GameState.self, from: JSONEncoder().encode(s))
        XCTAssertEqual(again, s)
    }

    func testIntroTickIsQuickAndOnlyInTheIntro() {
        var s = GameState(now: at(5, 23, 30)) // after bedtime: the intro runs anyway
        XCTAssertFalse(s.introDone)
        let t = s.addTask(title: "Clean up room", now: at(5, 23, 30), calendar: cal)
        let trip = s.introTick(t.id, now: at(5, 23, 30), calendar: cal)
        XCTAssertEqual(trip?.nectar, 21)
        XCTAssertEqual(s.streak.count, 1)
        let events = s.advance(to: at(5, 23, 31), calendar: cal)
        XCTAssertEqual(events, [.foragersReturned(scout: trip!.scout, nectar: 21)])
        s.honey = 10
        s.introTopUp(honey: 100)
        XCTAssertEqual(s.honey, 100)
        XCTAssertTrue(s.finishNow(s.builds.first?.id ?? UUID(), free: true) == false)
        s.setIntro(step: 18, done: true)
        let u = s.addTask(title: "Workout", now: at(6, 9), calendar: cal)
        XCTAssertNil(s.introTick(u.id, now: at(6, 9), calendar: cal))
        s.honey = 10
        s.introTopUp(honey: 100)
        XCTAssertEqual(s.honey, 10)
    }

    func testTickRulesAndForagers() {
        var s = GameState(now: at(5, 9))
        let a = s.addTask(title: "Read", now: at(5, 9), calendar: cal)
        let b = s.addTask(title: "Walk", now: at(5, 9), calendar: cal)
        XCTAssertEqual(s.tick(a.id, now: at(5, 9, 5), calendar: cal), .tooNew(until: at(5, 9, 15)))
        guard case .sent(let trip) = s.tick(a.id, now: at(5, 9, 20), tripMinutes: 30, calendar: cal) else { return XCTFail() }
        XCTAssertEqual(trip.nectar, 21) // 20 x (1 + 10 bees x 0.5%)
        XCTAssertEqual(s.tick(b.id, now: at(5, 9, 30), calendar: cal), .tooSoon(until: at(5, 9, 50)))
        XCTAssertEqual(s.tick(a.id, now: at(5, 10), calendar: cal), .alreadyDone)
        XCTAssertEqual(s.streak.count, 1)
        XCTAssertEqual(s.royalJelly, 1) // day 1 milestone

        s.advance(to: at(5, 9, 49), calendar: cal)
        XCTAssertEqual(s.nectar, 0)
        let events = s.advance(to: at(5, 9, 50), calendar: cal)
        XCTAssertEqual(events, [.foragersReturned(scout: trip.scout, nectar: 21)])
        XCTAssertEqual(s.nectar, 21, accuracy: 0.01)
        // Ripens at 15 an hour with no gallery.
        s.advance(to: at(5, 10, 50), calendar: cal)
        XCTAssertEqual(s.nectar, 6, accuracy: 0.01)
        // Ripe honey waits in the cells until it is collected.
        XCTAssertEqual(s.honey, 120, accuracy: 0.01)
        XCTAssertEqual(s.waiting(.honey), 15, accuracy: 0.01)
        XCTAssertEqual(s.collect(.honey), 15, accuracy: 0.01)
        XCTAssertEqual(s.honey, 135, accuracy: 0.01)
        XCTAssertEqual(s.waiting(.honey), 0, accuracy: 0.01)
        // After bedtime the hive is asleep.
        XCTAssertEqual(s.tick(b.id, now: at(5, 23, 30), calendar: cal), .hiveAsleep)
    }

    func testSelfReportedCapAndPlanningBonus() {
        var s = GameState(now: at(5, 8))
        s.bees = 0
        var ids: [UUID] = []
        for i in 0..<7 { ids.append(s.addTask(title: "T\(i)", now: at(5, 8), calendar: cal).id) }
        var pays: [Double] = []
        for (i, id) in ids.enumerated() {
            guard case .sent(let trip) = s.tick(id, now: at(5, 9 + i), tripMinutes: 20, calendar: cal) else { return XCTFail("tick \(i)") }
            pays.append(trip.nectar)
        }
        XCTAssertEqual(pays, [20, 20, 20, 20, 20, 20, 5])
        // Written the evening before: pays 30 and can be ticked without the 15-minute wait.
        let planned = s.addTask(title: "Plan", forTomorrow: true, now: at(5, 21), calendar: cal)
        XCTAssertEqual(planned.day, "2027-01-06")
        XCTAssertEqual(s.tick(planned.id, now: at(5, 21, 30), calendar: cal), .notToday)
        guard case .sent(let trip) = s.tick(planned.id, now: at(6, 8), tripMinutes: 20, calendar: cal) else { return XCTFail() }
        XCTAssertEqual(trip.nectar, 30)
    }

    func testNectarCapMakesForagersWait() {
        var s = GameState(now: at(5, 9))
        s.honey = 0
        s.trips = [ForagerTrip(scout: "Sage", nectar: 200, leftAt: at(5, 9), returnsAt: at(5, 9, 30), taskTitle: "x")]
        s.advance(to: at(5, 9, 30), calendar: cal)
        XCTAssertEqual(s.nectar, 150)
        XCTAssertEqual(s.nectarWaiting, 50)
        XCTAssertTrue(s.foragersWaiting)
        // Ripening frees no room: ripe honey stays in the cells until it is collected.
        s.advance(to: at(5, 11, 30), calendar: cal)
        XCTAssertEqual(s.honey, 0)
        XCTAssertEqual(s.waiting(.honey), 30, accuracy: 0.01)
        XCTAssertEqual(s.nectar, 120, accuracy: 0.01)
        XCTAssertEqual(s.nectarWaiting, 50, accuracy: 0.01)
        XCTAssertEqual(s.trembleCause, .honeyWaiting)
        // Collecting carries it to the stores and lets waiting foragers in.
        XCTAssertEqual(s.collect(.honey), 30, accuracy: 0.01)
        XCTAssertEqual(s.honey, 30, accuracy: 0.01)
        XCTAssertEqual(s.nectar, 150, accuracy: 0.01)
        XCTAssertEqual(s.nectarWaiting, 20, accuracy: 0.01)
    }

    func testFullCellsStopAndFullStoresKeepTheRest() {
        var s = GameState(now: at(5, 9))
        s.honey = s.honeyCap - 40
        s.nectar = 150
        // Ten hours ripens all 150; the cells hold no more than that however long it is left.
        s.advance(to: at(6, 9), calendar: cal)
        XCTAssertEqual(s.waiting(.honey), 150, accuracy: 0.01)
        XCTAssertTrue(s.isHoldFull(.honey))
        XCTAssertTrue(s.showsCollect(.honey))
        XCTAssertEqual(s.nectarRoom, 0, accuracy: 0.01)
        // Only 40 fits in the stores. The other 110 stays in the cells; nothing is lost.
        XCTAssertEqual(s.collect(.honey), 40, accuracy: 0.01)
        XCTAssertEqual(s.honey, s.honeyCap, accuracy: 0.01)
        XCTAssertEqual(s.waiting(.honey), 110, accuracy: 0.01)
        XCTAssertTrue(s.storesFull(for: .honey))
        XCTAssertEqual(s.collect(.honey), 0)
        // A bigger chamber holds more.
        s.placed = s.structures.map { var c = $0; if c.kind == .nectarCells { c.level = 2 }; return c }
        XCTAssertEqual(s.hold(.honey), 300)
    }

    func testPollenWaitsAtTheQueensChamber() {
        var s = GameState(now: at(5, 9))
        // 20 locked hours would be 100 pollen; a level 1 chamber holds 60.
        s.advance(to: at(6, 5), lockOnSince: at(5, 9), calendar: cal)
        XCTAssertEqual(s.pollen, 0)
        XCTAssertEqual(s.waiting(.pollen), 60, accuracy: 0.01)
        XCTAssertTrue(s.isHoldFull(.pollen))
        XCTAssertEqual(s.collect(.pollen), 60, accuracy: 0.01)
        XCTAssertEqual(s.pollen, 60, accuracy: 0.01)
        XCTAssertEqual(s.waiting(.pollen), 0)
        XCTAssertFalse(s.showsCollect(.pollen))
    }

    func testUpgradingEmptiesTheChamberFirst() {
        var s = GameState(now: at(5, 9))
        s.placed = s.structures.map { var c = $0; if c.kind == .queensChamber { c.level = 2 }; return c }
        s.honey = 400
        s.ripeHoney = 50
        XCTAssertNil(s.upgrade(id(s, .nectarCells), now: at(5, 9)))
        XCTAssertEqual(s.honey, 400 - Balance.cost(.nectarCells, toLevel: 2).honey + 50, accuracy: 0.01)
        XCTAssertEqual(s.waiting(.honey), 0)
    }

    func testASaveFromBeforeCollectingKeepsEverything() throws {
        var s = GameState(now: at(5, 9))
        s.honey = 321; s.nectar = 77; s.pollen = 33; s.nectarWaiting = 12
        var json = try XCTUnwrap(JSONSerialization.jsonObject(with: JSONEncoder().encode(s)) as? [String: Any])
        json["ripeHoney"] = nil
        json["pollenWaiting"] = nil
        let old = try JSONDecoder().decode(GameState.self, from: JSONSerialization.data(withJSONObject: json))
        XCTAssertNil(old.ripeHoney)
        XCTAssertEqual(old.honey, 321)
        XCTAssertEqual(old.nectar, 77)
        XCTAssertEqual(old.pollen, 33)
        XCTAssertEqual(old.nectarWaiting, 12)
        XCTAssertEqual(old.waiting(.honey), 0)
        XCTAssertEqual(old.waiting(.pollen), 0)
        var later = old
        later.advance(to: at(5, 10), calendar: cal)
        // Nothing is taken away; the hour's ripening now waits in the cells.
        XCTAssertEqual(later.honey, 321)
        XCTAssertEqual(later.pollen, 33)
        XCTAssertEqual(later.nectar + later.nectarWaiting + later.waiting(.honey), 89, accuracy: 0.01)
    }

    func testPollenFromLockedHoursRaisesBees() {
        var s = GameState(now: at(5, 9))
        s.placed?.append(Structure(kind: .broodNursery, level: 1, at: Hex(2, 2)))
        s.advance(to: at(5, 13), lockOnSince: at(5, 11), calendar: cal)
        // 2 locked hours = 10 pollen = 1 bee.
        XCTAssertEqual(s.tally.pollenEarned, 10, accuracy: 0.01)
        // Nurses can only use pollen that has been collected.
        XCTAssertEqual(s.bees, 10)
        s.collect(.pollen)
        s.advance(to: at(5, 14), lockOnSince: nil, calendar: cal)
        XCTAssertEqual(s.bees, 11)
        // Lock off: nothing.
        s.advance(to: at(5, 20), lockOnSince: nil, calendar: cal)
        XCTAssertEqual(s.bees, 11)
        // Nights count too: 12 locked hours fill the chamber's 60.
        s.advance(to: at(6, 8), lockOnSince: at(5, 20), calendar: cal)
        XCTAssertEqual(s.collect(.pollen), 60, accuracy: 0.01)
        s.advance(to: at(6, 12), lockOnSince: nil, calendar: cal)
        XCTAssertEqual(s.bees, 17)
    }

    func testVigorAndNightShiftSpeedBuilds() {
        var s = GameState(now: at(5, 22))
        s.honey = 1000
        s.placed?[0].level = 3
        s.bees = 0 // no builders, so only vigor and the night shift set the pace
        XCTAssertNil(s.upgrade(id(s, .nectarCells), now: at(5, 22))) // 15 minutes of work
        s.builds[0].remainingWork = 10 * 3600
        // Put to bed on time at 22:30: double speed until 7:00.
        s.advance(to: at(5, 22, 30), calendar: cal)
        XCTAssertTrue(s.putToBed(now: at(5, 22, 30), calendar: cal))
        // 0.5 h done, 9.5 h left, at 2x = 4 h 45 min.
        XCTAssertEqual(s.projectedFinish(of: s.builds[0], calendar: cal), at(6, 3, 15))
        s.advance(to: at(6, 3, 14), calendar: cal)
        XCTAssertEqual(s.level(.nectarCells), 1)
        s.advance(to: at(6, 3, 16), calendar: cal)
        XCTAssertEqual(s.level(.nectarCells), 2)

        // Late to bed: no night shift.
        var late = GameState(now: at(5, 23, 45))
        XCTAssertFalse(late.putToBed(now: at(5, 23, 45), calendar: cal))
        XCTAssertNil(late.nightShift)
    }

    func testMorningReportSetsVigor() {
        var s = GameState(now: at(5, 20))
        XCTAssertNotNil(s.wake(now: at(5, 20), sleep: nil, calendar: cal))
        s.addTask(title: Measure.sleepGoal.title, repeats: true, measure: .sleepGoal, now: at(5, 20), calendar: cal)
        s.putToBed(now: at(5, 23), calendar: cal)
        s.advance(to: at(6, 7, 5), calendar: cal)
        XCTAssertTrue(s.morningReportDue(now: at(6, 7, 5), calendar: cal))
        let night = SleepSummary(source: .health, bedtime: at(5, 23), wake: at(6, 7), asleepSeconds: 8 * 3600,
                                 hrv: 60, restingHR: 50, hrvBaseline: 55, restingHRBaseline: 52)
        let report = s.wake(now: at(6, 7, 5), sleep: night, calendar: cal)
        XCTAssertEqual(report?.vigor.level, .thriving)
        XCTAssertEqual(report?.vigor.score, 100)
        XCTAssertEqual(report?.nightShiftKept, true)
        XCTAssertNil(s.inBedSince)
        XCTAssertEqual(s.vigorMultiplier(at: at(6, 12), calendar: cal), 1.5)
        XCTAssertEqual(s.vigorMultiplier(at: at(7, 5), calendar: cal), 1.0)
        XCTAssertNil(s.wake(now: at(6, 9), sleep: night, calendar: cal))
        // The repeating sleep-goal task was made for today and confirmed by the phone,
        // and synced sleep does not count toward the streak.
        let task = s.tasks(on: "2027-01-06").first { $0.measure == .sleepGoal }
        XCTAssertEqual(task?.isDone, true)
        XCTAssertEqual(task?.nectarPaid, 63)
        XCTAssertEqual(s.streak.count, 0)

        // Three thriving nights in a row is Peak.
        for d in 7...8 {
            let n = SleepSummary(source: .health, bedtime: at(d - 1, 23), wake: at(d, 7), asleepSeconds: 8 * 3600)
            s.advance(to: at(d, 7, 5), calendar: cal)
            let r = s.wake(now: at(d, 7, 5), sleep: n, calendar: cal)
            XCTAssertEqual(r?.vigor.level, d == 8 ? .peak : .thriving)
        }
    }

    func testManualSleepCapsAtSteadyAndPoorNightNeverPenalises() {
        var s = GameState(now: at(5, 20))
        _ = s.wake(now: at(5, 20), sleep: nil, calendar: cal)
        s.putToBed(now: at(5, 23), calendar: cal)
        s.advance(to: at(6, 7), calendar: cal)
        let r = s.wake(now: at(6, 7), sleep: nil, calendar: cal)
        XCTAssertEqual(r?.sleep?.source, .manual)
        XCTAssertEqual(r?.vigor.level, .steady)

        let bad = SleepSummary(source: .health, bedtime: at(6, 3), wake: at(6, 7), asleepSeconds: 4 * 3600)
        XCTAssertEqual(VigorScore.level(score: VigorScore.score(bad, targets: s.targets, calendar: cal), source: .health), .resting)
        XCTAssertEqual(VigorLevel.resting.multiplier, 1.0)
    }

    func testLateSleepSyncCanRaiseVigor() {
        var s = GameState(now: at(6, 7))
        _ = s.wake(now: at(6, 7), sleep: nil, calendar: cal)
        XCTAssertEqual(s.vigor?.level, .resting)
        let night = SleepSummary(source: .health, bedtime: at(5, 23), wake: at(6, 7), asleepSeconds: 8 * 3600)
        s.setVigor(from: night, now: at(6, 9), calendar: cal)
        XCTAssertEqual(s.vigor?.level, .thriving)
        XCTAssertEqual(s.thrivingRun, 1)
        s.setVigor(from: night, now: at(6, 10), calendar: cal)
        XCTAssertEqual(s.thrivingRun, 1)
    }

    func testStreakReservesAndLoss() {
        var s = GameState(now: at(5, 9))
        s.honey = 1000
        s.honey = min(s.honey, s.honeyCap)
        _ = s.sealJournal(wentWell: "ok", gotInTheWay: "", now: at(5, 21), tripMinutes: 20, calendar: cal)
        XCTAssertEqual(s.streak.count, 1)
        // Next day, an action: streak 2.
        s.advance(to: at(6, 21), calendar: cal)
        _ = s.sealJournal(wentWell: "ok", gotInTheWay: "", now: at(6, 21), tripMinutes: 20, calendar: cal)
        XCTAssertEqual(s.streak.count, 2)
        // Skip the 7th entirely; on the 8th honey covers it.
        s.honey = 500
        let events = s.advance(to: at(8, 9), calendar: cal)
        XCTAssertTrue(events.contains(.streakSaved(honey: 50)))
        XCTAssertEqual(s.streak.count, 2)
        s.markAction(now: at(8, 9), calendar: cal)
        XCTAssertEqual(s.streak.count, 3)
        // Not charged twice for the same missed day.
        let again = s.advance(to: at(8, 12), calendar: cal)
        XCTAssertFalse(again.contains { if case .streakSaved = $0 { return true } else { return false } })
        // Too little honey: the streak ends.
        s.honey = 10
        let lost = s.advance(to: at(10, 9), calendar: cal)
        XCTAssertTrue(lost.contains(.streakLost(was: 3)))
        XCTAssertEqual(s.streak.count, 0)
    }

    func testJournalPaysOnceAndCarryOver() {
        var s = GameState(now: at(5, 9))
        let t = s.addTask(title: "Laundry", now: at(5, 9), calendar: cal)
        let trip = s.sealJournal(wentWell: "a", gotInTheWay: "b", now: at(5, 21), tripMinutes: 20, calendar: cal)
        XCTAssertEqual(trip?.nectar, 42)
        XCTAssertNil(s.sealJournal(wentWell: "edited", gotInTheWay: "b", now: at(5, 21, 5), calendar: cal))
        XCTAssertEqual(s.journalEntry(on: "2027-01-05")?.wentWell, "edited")
        s.carryOver(t.id, now: at(5, 21), calendar: cal)
        XCTAssertEqual(s.tasks(on: "2027-01-06").map(\.title), ["Laundry"])
        XCTAssertTrue(s.tasks[0].plannedAhead)
    }

    func testHabitRepeatsAndWeekBonus() {
        var s = GameState(now: at(5, 8))
        s.bees = 0
        s.addTask(title: "Stretch", repeats: true, now: at(5, 8), calendar: cal)
        var pays: [Double] = []
        for d in 5...11 {
            s.advance(to: at(d, 9), calendar: cal)
            s.prepareDay(now: at(d, 9), calendar: cal)
            let task = s.tasks(on: GameState.day(of: at(d, 9), calendar: cal)).first!
            guard case .sent(let trip) = s.tick(task.id, now: at(d, 9), tripMinutes: 20, calendar: cal) else { return XCTFail("day \(d)") }
            pays.append(trip.nectar)
        }
        XCTAssertEqual(pays.last, 80) // 30 planned + 50 for the week
        XCTAssertEqual(pays[1], 30)
        XCTAssertEqual(s.streak.count, 7)
    }

    func testAlertsQuietAtNightAndCapped() {
        var s = GameState(now: at(5, 12))
        for i in 0..<5 {
            s.trips.append(ForagerTrip(scout: "S\(i)", nectar: 20, leftAt: at(5, 12), returnsAt: at(5, 13 + i), taskTitle: "t"))
        }
        s.trips.append(ForagerTrip(scout: "Night", nectar: 20, leftAt: at(5, 22), returnsAt: at(5, 23, 30), taskTitle: "t"))
        let alerts = s.plannedAlerts(now: at(5, 12), calendar: cal)
        XCTAssertEqual(alerts.filter { $0.id.hasPrefix("trip-") }.count, 3)
        XCTAssertFalse(alerts.contains { $0.title.hasPrefix("Night") })
        XCTAssertEqual(alerts.last?.fireAt, at(6, 7))
    }

    func testSaveAndLoadRoundTrip() throws {
        var s = GameState(now: at(5, 9))
        s.addTask(title: "Read", repeats: true, now: at(5, 9), calendar: cal)
        s.place(.broodNursery, at: Hex(2, 2), now: at(5, 9))
        let data = try JSONEncoder().encode(s)
        XCTAssertEqual(try JSONDecoder().decode(GameState.self, from: data), s)
    }
}
