import XCTest
@testable import NectarCore

/// The daily basket, the next goal, the empty plots and the next wasps. January 4, 2027 is a Monday.
final class NextTests: XCTestCase {
    var cal: Calendar = {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "America/Los_Angeles")!
        return c
    }()

    func at(_ day: Int, _ hour: Int, _ minute: Int = 0) -> Date {
        cal.date(from: DateComponents(year: 2027, month: 1, day: day, hour: hour, minute: minute))!
    }

    func hive(made day: Int = 1) -> GameState {
        var s = GameState(now: at(day, 9))
        s.setIntro(step: 0, done: true)
        return s
    }

    func add(_ s: inout GameState, _ kind: StructureKind, level: Int) {
        s.placed = s.structures + [Structure(kind: kind, level: level, at: s.suggestedSpot(for: kind)!)]
    }

    func setLevel(_ s: inout GameState, _ kind: StructureKind, _ level: Int) {
        s.placed = s.structures.map { var t = $0; if t.kind == kind { t.level = level }; return t }
    }

    func doTasks(_ n: Int, _ s: inout GameState, at now: Date) {
        for _ in 0..<n {
            let t = s.addTask(title: "x", now: now, calendar: cal)
            let i = s.tasks.firstIndex { $0.id == t.id }!
            _ = s.complete(at: i, now: now, tripMinutes: 20, calendar: cal)
        }
    }

    // MARK: Basket

    func testThreeDeedsFillTheBasketAndItOpensOnce() {
        var s = hive()
        s.advance(to: at(4, 10), calendar: cal)
        XCTAssertEqual(s.basketFill, 0)
        XCTAssertNil(s.openBasket())
        doTasks(2, &s, at: at(4, 10))
        XCTAssertFalse(s.basketReady)
        s.sealJournal(wentWell: "a", gotInTheWay: "b", now: at(4, 11), calendar: cal)
        XCTAssertTrue(s.basketReady)
        let honey = s.honey
        XCTAssertEqual(s.openBasket(), BasketReward(honey: 30, pollen: 5, royalJelly: 0))
        XCTAssertEqual(s.honey, honey + 30)
        XCTAssertNil(s.openBasket())
        doTasks(3, &s, at: at(4, 12))
        XCTAssertFalse(s.basketReady)
    }

    func testFullBasketIsPaidWhenTheDayTurnsAndAnUnfilledOneIsNot() {
        var s = hive()
        s.advance(to: at(4, 10), calendar: cal)
        doTasks(3, &s, at: at(4, 10))
        s.advance(to: at(4, 23), calendar: cal)
        let honey = s.honey
        s.advance(to: at(5, 5), calendar: cal)
        XCTAssertEqual(s.honey, honey + 30)
        XCTAssertEqual(s.basket, DailyBasket(day: "2027-01-05"))
        doTasks(1, &s, at: at(5, 10))
        s.advance(to: at(6, 5), calendar: cal)
        XCTAssertEqual(s.honey, honey + 30)
    }

    func testAnOpenedBasketIsNotPaidAgain() {
        var s = hive()
        s.advance(to: at(4, 10), calendar: cal)
        doTasks(3, &s, at: at(4, 10))
        s.openBasket()
        let honey = s.honey
        s.advance(to: at(5, 5), calendar: cal)
        XCTAssertEqual(s.honey, honey)
    }

    func testEverySeventhStreakDayHoldsRoyalJelly() {
        var s = hive()
        s.advance(to: at(4, 10), calendar: cal)
        s.streak = Streak(count: 6, best: 6, lastActionDay: "2027-01-03", milestonesPaid: [1, 3, 7])
        XCTAssertEqual(s.basketReward.royalJelly, 1)
        XCTAssertEqual(s.basketDaysToJelly, 0)
        doTasks(3, &s, at: at(4, 10))
        XCTAssertEqual(s.streak.count, 7)
        XCTAssertEqual(s.basketReward.royalJelly, 1)
        let jelly = s.royalJelly
        s.openBasket()
        XCTAssertEqual(s.royalJelly, jelly + 1)
        s.advance(to: at(5, 5), calendar: cal)
        XCTAssertEqual(s.basketDaysToJelly, 6)
    }

    func testBasketStaysShutWithoutRoom() {
        var s = hive()
        s.advance(to: at(4, 10), calendar: cal)
        doTasks(3, &s, at: at(4, 10))
        s.honey = s.honeyCap - 10
        XCTAssertNil(s.openBasket())
        XCTAssertTrue(s.basketReady)
    }

    func testNoBasketDuringTheIntroAndOldSavesLoad() throws {
        var s = GameState(now: at(4, 9))
        s.advance(to: at(4, 10), calendar: cal)
        XCTAssertNil(s.basket)
        let again = try JSONDecoder().decode(GameState.self, from: JSONEncoder().encode(s))
        XCTAssertEqual(again, s)
    }

    // MARK: Next goal

    func testGoalLeadsToTheQueensNextLevel() {
        var s = hive()
        s.honey = 20
        XCTAssertEqual(s.nextGoal?.kind, .broodNursery)
        XCTAssertNil(s.nextGoal?.structureID)
        XCTAssertEqual(s.nextGoal?.share, 0.5)
        add(&s, .broodNursery, level: 1)
        XCTAssertEqual(s.nextGoal?.kind, .ripeningGallery)
        add(&s, .ripeningGallery, level: 1)
        XCTAssertEqual(s.nextGoal?.kind, .queensChamber)
        XCTAssertEqual(s.nextGoal?.toLevel, 2)
        XCTAssertEqual(s.nextGoal?.honey, 180)
        XCTAssertEqual(s.nextGoal?.isReady, false)
        s.honey = 200
        XCTAssertEqual(s.nextGoal?.isReady, true)
        // While the queen's chamber is being built, the goal is something else.
        let queen = s.structures.first { $0.kind == .queensChamber }!
        XCTAssertNil(s.upgrade(queen.id, now: at(4, 10)))
        XCTAssertNotNil(s.nextGoal)
        XCTAssertNotEqual(s.nextGoal?.kind, .queensChamber)
        XCTAssertEqual(s.nextGoal?.isReady, false)
    }

    func testWhileTheLastNeedIsBuiltTheGoalIsTheQueen() {
        var s = hive()
        s.honey = 500
        for kind in [StructureKind.broodNursery, .guardPost] { add(&s, kind, level: 1) }
        XCTAssertNil(s.place(.ripeningGallery, at: s.suggestedSpot(for: .ripeningGallery)!, now: at(4, 10)))
        XCTAssertEqual(s.nextGoal?.kind, .queensChamber)
        XCTAssertEqual(s.nextGoal?.isReady, false)
    }

    func testEveryGoalFitsInTheStoresAndAFinishedHiveHasNone() {
        for level in 1...4 {
            var s = hive()
            for kind in [StructureKind.broodNursery, .ripeningGallery] { add(&s, kind, level: 1) }
            for kind in StructureKind.chambers { setLevel(&s, kind, level) }
            for _ in 0..<12 {
                guard let goal = s.nextGoal, goal.toLevel <= level + 1 else { break }
                XCTAssertLessThanOrEqual(goal.honey, s.honeyCap, "\(goal)")
                if let id = goal.structureID { s.placed = s.structures.map { var t = $0; if t.id == id { t.level += 1 }; return t } }
                else { add(&s, goal.kind, level: 1) }
            }
        }
        var done = hive()
        done.placed = done.structures.map { var t = $0; t.level = 5; return t }
        for kind in StructureKind.chambers where kind != .queensChamber {
            while done.count(kind) < Balance.maxCount(kind, chamberLevel: 5) { add(&done, kind, level: 5) }
        }
        XCTAssertNil(done.nextGoal)
        XCTAssertTrue(done.openPlots.isEmpty)
    }

    // MARK: Plots

    func testPlotsAreFreeApartAndNeverTooMany() {
        for chamber in 1...5 {
            var s = hive()
            setLevel(&s, .queensChamber, chamber)
            let plots = s.openPlots
            XCTAssertFalse(plots.isEmpty)
            XCTAssertLessThanOrEqual(plots.count, Balance.mostPlots)
            var seen = Set<Hex>()
            for plot in plots {
                XCTAssertTrue(s.fits(plot.kind, at: plot.at))
                for cell in Balance.footprint(plot.kind).map({ $0 + plot.at }) { XCTAssertTrue(seen.insert(cell).inserted) }
            }
        }
    }

    func testYoungHivePlotsAreNotBelowItsChambers() {
        var s = hive()
        add(&s, .broodNursery, level: 1)
        func rows(_ kind: StructureKind, _ at: Hex) -> [Int] { Balance.footprint(kind).map { ($0 + at).r } }
        let lowest = s.structures.filter { !$0.kind.isInstant }.flatMap { rows($0.kind, $0.at) }.max()!
        XCTAssertEqual(s.openPlots.count, Balance.mostPlots)
        for plot in s.openPlots {
            XCTAssertLessThanOrEqual(rows(plot.kind, plot.at).max()!, lowest)
        }
    }

    func testLockedPlotSaysWhichLevelOpensIt() {
        var s = hive()
        setLevel(&s, .queensChamber, 2)
        for kind in [StructureKind.broodNursery, .ripeningGallery, .guardPost] { add(&s, kind, level: 1) }
        let plots = s.openPlots
        XCTAssertEqual(plots.count, 2)
        XCTAssertEqual(plots.map(\.opensAt), [3, 3])
        // A kind the hive has none of comes first.
        XCTAssertEqual(plots.first?.kind, .pollenPantry)
        XCTAssertNotNil(s.placeBlock(plots[0].kind))
    }

    // MARK: Wasps

    func testOutlookAgreesWithTheRaidThatComes() {
        var s = hive()
        s.advance(to: at(4, 10), calendar: cal)
        let monday = s.raidOutlook(now: at(4, 10), calendar: cal)
        XCTAssertEqual(monday, RaidOutlook(wasps: 4, landsAt: at(9, 17), isSighted: false))
        s.advance(to: at(6, 10), calendar: cal)
        XCTAssertEqual(s.raidOutlook(now: at(6, 10), calendar: cal), RaidOutlook(wasps: 4, landsAt: at(9, 17), isSighted: true))
        s.advance(to: at(9, 18), calendar: cal)
        XCTAssertEqual(s.raidOutlook(now: at(9, 18), calendar: cal)?.landsAt, at(16, 17))
        XCTAssertEqual(s.raidOutlook(now: at(10, 18), calendar: cal)?.isSighted, false)
    }

    func testYoungHiveIsToldOfTheWeekAfter() {
        var s = hive(made: 5)
        s.advance(to: at(5, 10), calendar: cal)
        XCTAssertEqual(s.raidOutlook(now: at(5, 10), calendar: cal)?.landsAt, at(16, 17))
    }

    func testNoOutlookBeforeTheFirstWeekComesToWasps() {
        var s = hive()
        s.beginFirstWeek(now: at(4, 10), calendar: cal)
        XCTAssertNil(s.raidOutlook(now: at(4, 10), calendar: cal))
    }
}
