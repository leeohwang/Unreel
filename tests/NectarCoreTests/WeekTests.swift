import XCTest
@testable import NectarCore

/// Weekly goals and wasp raids. January 4, 2027 is a Monday.
final class WeekTests: XCTestCase {
    var cal: Calendar = {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "America/Los_Angeles")!
        return c
    }()

    func at(_ day: Int, _ hour: Int, _ minute: Int = 0) -> Date {
        cal.date(from: DateComponents(year: 2027, month: 1, day: day, hour: hour, minute: minute))!
    }

    /// A hive past its intro, made in the last days of December.
    func hive() -> GameState {
        var s = GameState(now: cal.date(from: DateComponents(year: 2026, month: 12, day: 28, hour: 9))!)
        s.setIntro(step: 0, done: true)
        return s
    }

    func add(_ s: inout GameState, _ kind: StructureKind, level: Int, at hex: Hex) {
        s.placed = s.structures + [Structure(kind: kind, level: level, at: hex)]
    }

    func testWeekRunsMondayToSundayFromFour() {
        XCTAssertEqual(GameState.weekStart(of: at(4, 3), calendar: cal), cal.date(from: DateComponents(year: 2026, month: 12, day: 28, hour: 4))!)
        XCTAssertEqual(GameState.weekStart(of: at(4, 4), calendar: cal), at(4, 4))
        XCTAssertEqual(GameState.weekStart(of: at(10, 23), calendar: cal), at(4, 4))
        XCTAssertEqual(GameState.weekEnd(of: at(6, 12), calendar: cal), at(11, 4))
        XCTAssertEqual(GameState.weekDays(of: at(6, 12), calendar: cal).first, "2027-01-04")
        XCTAssertEqual(GameState.weekDays(of: at(6, 12), calendar: cal).last, "2027-01-10")
        XCTAssertEqual(GameState.daysLeftInWeek(after: at(8, 12), calendar: cal), 2)
    }

    func testNothingHappensDuringTheIntro() {
        var s = GameState(now: at(1, 9))
        s.advance(to: at(9, 18), calendar: cal)
        XCTAssertNil(s.week)
        XCTAssertTrue(s.goalOffers(now: at(9, 18), calendar: cal).isEmpty)
    }

    func testOldSaveLoadsWithoutAWeek() throws {
        var s = hive()
        s.advance(to: at(4, 9), calendar: cal)
        var json = try JSONSerialization.jsonObject(with: JSONEncoder().encode(s)) as! [String: Any]
        XCTAssertNotNil(json["week"])
        json["week"] = nil
        let old = try JSONDecoder().decode(GameState.self, from: JSONSerialization.data(withJSONObject: json))
        XCTAssertNil(old.week)
        let again = try JSONDecoder().decode(GameState.self, from: JSONEncoder().encode(s))
        XCTAssertEqual(again, s)
    }

    func testGoalKindChangesEveryWeek() {
        let a = GameState.goalKind(inWeekOf: at(5, 12), calendar: cal)
        let b = GameState.goalKind(inWeekOf: at(12, 12), calendar: cal)
        let c = GameState.goalKind(inWeekOf: at(19, 12), calendar: cal)
        XCTAssertEqual(Set([a, b, c]).count, 3)
        XCTAssertEqual(GameState.goalKind(inWeekOf: at(26, 12), calendar: cal), a)
        XCTAssertEqual(GameState.goalKind(inWeekOf: at(4, 4), calendar: cal), GameState.goalKind(inWeekOf: at(10, 23), calendar: cal))
    }

    /// The first Monday of January 2027 whose goal is `kind`.
    func monday(for kind: WeeklyGoalKind) -> Int {
        [4, 11, 18].first { GameState.goalKind(inWeekOf: at($0, 12), calendar: cal) == kind }!
    }

    func testTaskGoalPaysRoyalJellyOnce() {
        let m = monday(for: .tasks)
        var s = hive()
        s.advance(to: at(m, 9), calendar: cal)
        let offers = s.goalOffers(now: at(m, 9), calendar: cal)
        XCTAssertEqual(offers.map(\.target), [10, 20, 30])
        XCTAssertEqual(offers.map(\.jelly), [1, 2, 3])
        XCTAssertEqual(offers.map(\.honey), [0, 0, 0], "honey only comes with the first week's goal")
        XCTAssertTrue(s.pickGoal(.small, now: at(m, 9), calendar: cal))
        XCTAssertFalse(s.pickGoal(.large, now: at(m, 9), calendar: cal))
        XCTAssertTrue(s.goalOffers(now: at(m, 9), calendar: cal).isEmpty)

        let jelly = s.royalJelly
        for i in 0..<9 {
            s.tasks.append(TaskItem(title: "t\(i)", day: GameState.day(of: at(m + 1, 10), calendar: cal), createdAt: at(m + 1, 8), completedAt: at(m + 1, 10)))
        }
        // A task from the week before doesn't count.
        s.tasks.append(TaskItem(title: "old", day: GameState.day(of: at(m - 1, 10), calendar: cal), createdAt: at(m - 1, 8), completedAt: at(m - 1, 10)))
        s.advance(to: at(m + 1, 11), calendar: cal)
        XCTAssertEqual(s.goalProgress(now: at(m + 1, 11), calendar: cal), 9)
        XCTAssertEqual(s.royalJelly, jelly)

        s.tasks.append(TaskItem(title: "last", day: GameState.day(of: at(m + 2, 10), calendar: cal), createdAt: at(m + 2, 8), completedAt: at(m + 2, 10)))
        s.advance(to: at(m + 2, 11), calendar: cal)
        XCTAssertEqual(s.royalJelly, jelly + 1)
        XCTAssertEqual(s.week?.goal?.isMet, true)
        XCTAssertEqual(s.week?.goalsMet, 1)
        s.advance(to: at(m + 3, 11), calendar: cal)
        XCTAssertEqual(s.royalJelly, jelly + 1)

        // Next Monday the goal is gone and a new one is on offer.
        s.advance(to: at(m + 7, 9), calendar: cal)
        XCTAssertNil(s.week?.goal)
        XCTAssertEqual(s.week?.goalsMet, 1)
        XCTAssertEqual(s.goalOffers(now: at(m + 7, 9), calendar: cal).count, 3)
    }

    func testSizesThatCanNoLongerBeReachedAreClosed() {
        let m = monday(for: .journal)
        var s = hive()
        // Friday: today, Saturday and Sunday are left.
        s.advance(to: at(m + 4, 9), calendar: cal)
        let offers = s.goalOffers(now: at(m + 4, 9), calendar: cal)
        XCTAssertEqual(offers.map(\.reachable), [true, false, false])
        XCTAssertFalse(s.pickGoal(.medium, now: at(m + 4, 9), calendar: cal))
        XCTAssertTrue(s.pickGoal(.small, now: at(m + 4, 9), calendar: cal))
    }

    func testSteadyMorningsAreCounted() {
        let m = monday(for: .steadyDays)
        var s = hive()
        s.advance(to: at(m, 9), calendar: cal)
        XCTAssertTrue(s.pickGoal(.small, now: at(m, 9), calendar: cal))
        let jelly = s.royalJelly
        for d in 0..<3 {
            s.vigor = Vigor(level: d == 1 ? .resting : .thriving, day: GameState.day(of: at(m + d, 9), calendar: cal), score: 80)
            s.advance(to: at(m + d, 10), calendar: cal)
        }
        XCTAssertEqual(s.goalProgress(now: at(m + 2, 10), calendar: cal), 2)
        s.vigor = Vigor(level: .steady, day: GameState.day(of: at(m + 3, 9), calendar: cal), score: 60)
        s.advance(to: at(m + 3, 10), calendar: cal)
        XCTAssertEqual(s.royalJelly, jelly + 1)
    }

    // MARK: Raids

    func testWaspsAreSightedWednesdayAndLandSaturday() {
        var s = hive()
        s.advance(to: at(5, 20), calendar: cal)
        XCTAssertNil(s.raidComing)
        XCTAssertEqual(s.weekAlerts(now: at(5, 20), calendar: cal).map(\.fireAt), [at(6, 9)])
        s.advance(to: at(6, 9, 1), calendar: cal)
        XCTAssertEqual(s.raidComing?.landsAt, at(9, 17))
        XCTAssertEqual(s.raidComing?.wasps, 4)
        XCTAssertEqual(s.weekAlerts(now: at(6, 10), calendar: cal).map(\.fireAt), [at(9, 17)])

        // No Guard Post: the wasps take a tenth of the nectar and nothing else.
        // By the time they land it has ripened, and uncollected honey is theirs to take too.
        s.honey = s.honeyCap
        s.nectar = 100
        let honey = s.honey, bees = s.bees
        s.advance(to: at(9, 17, 1), calendar: cal)
        XCTAssertNil(s.raidComing)
        let outcome = s.raidToShow!
        XCTAssertFalse(outcome.drivenOff)
        XCTAssertEqual(outcome.nectarLost, 10)
        XCTAssertEqual(s.bees, bees)
        XCTAssertGreaterThanOrEqual(s.honey, honey)
        s.markRaidSeen()
        XCTAssertNil(s.raidToShow)
        // One raid a week.
        s.advance(to: at(10, 12), calendar: cal)
        XCTAssertNil(s.raidComing)
        XCTAssertTrue(s.weekAlerts(now: at(10, 12), calendar: cal).isEmpty)
    }

    func testAGuardPostNearTheStoresDrivesThemOff() {
        var s = hive()
        // The honey stores stand at (-4, 2).
        add(&s, .guardPost, level: 1, at: Hex(-4, 5))
        // The post's own points, plus one for each bee on guard (Roles.swift).
        XCTAssertEqual(s.raidDefence.posts, 4)
        XCTAssertEqual(s.raidDefence.total, 4 + s.guardBees)
        XCTAssertEqual(s.raidDefence.idlePosts, 0)
        s.advance(to: at(6, 10), calendar: cal)
        s.nectar = 100
        s.honey = 200
        s.advance(to: at(9, 18), calendar: cal)
        let outcome = s.raidToShow!
        XCTAssertTrue(outcome.drivenOff)
        XCTAssertEqual(outcome.nectarLost, 0)
        XCTAssertEqual(outcome.honeyWon, 20)
        XCTAssertEqual(s.week?.raidsDrivenOff, 1)
    }

    func testAFarPostCountsHalfAndWallsCutTheLoss() {
        var s = hive()
        add(&s, .guardPost, level: 1, at: Hex(8, -10))
        XCTAssertEqual(s.raidDefence.posts, 2)
        XCTAssertEqual(s.raidDefence.idlePosts, 1)
        s.nectar = 100
        // Twice as many wasps as the defence holds, so half get through: half of ten percent.
        let wasps = s.raidDefence.total * 2
        XCTAssertEqual(s.raidLoss(wasps: wasps), 5)
        // Ten wall pieces by the honey stores cut the cap by 30 percent.
        let ring = [Hex(-5, 2), Hex(-5, 3), Hex(-4, 4), Hex(-3, 4), Hex(-2, 2), Hex(-3, 0), Hex(-4, 1), Hex(-2, 1), Hex(-5, 4), Hex(-2, 3)]
        for hex in ring { add(&s, .wall, level: 1, at: hex) }
        add(&s, .wall, level: 1, at: Hex(9, 0))
        XCTAssertEqual(s.raidDefence.walls, 10)
        XCTAssertEqual(s.raidLoss(wasps: wasps), 3)
    }

    func testAnAbsentHiveIsNotRaided() {
        var s = hive()
        s.nectar = 100
        // Not opened between Wednesday and Saturday: no raid that week.
        s.advance(to: at(5, 9), calendar: cal)
        s.advance(to: at(10, 9), calendar: cal)
        XCTAssertNil(s.raidComing)
        XCTAssertNil(s.raidToShow)
        // Sighted, then away for three weeks: forgotten.
        s.advance(to: at(13, 12), calendar: cal)
        XCTAssertNotNil(s.raidComing)
        let nectarBefore = s.nectar + s.honey
        s.honey = 0
        s.nectar = 100
        s.advance(to: at(30, 12), calendar: cal)
        XCTAssertNil(s.raidToShow)
        XCTAssertGreaterThan(nectarBefore, 0)
        XCTAssertGreaterThan(s.nectar + s.waiting(.honey), 99)
    }

    func testAYoungHiveIsLeftAlone() {
        var s = GameState(now: at(5, 9))
        s.setIntro(step: 0, done: true)
        s.advance(to: at(7, 9), calendar: cal)
        XCTAssertNil(s.raidComing)
        XCTAssertTrue(s.weekAlerts(now: at(5, 10), calendar: cal).isEmpty)
        s.advance(to: at(13, 10), calendar: cal)
        XCTAssertNotNil(s.raidComing)
    }

    func testARaidLeftOverFromLastWeekLandsOnReturn() {
        var s = hive()
        s.advance(to: at(8, 9), calendar: cal)
        XCTAssertNotNil(s.raidComing)
        s.nectar = 100
        s.honey = 0
        // Back on Monday: it landed on Saturday.
        s.advance(to: at(11, 9), calendar: cal)
        XCTAssertEqual(s.week?.start, "2027-01-11")
        XCTAssertNotNil(s.raidToShow)
        XCTAssertNil(s.raidComing)
    }
}
