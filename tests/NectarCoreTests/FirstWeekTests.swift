import XCTest
@testable import NectarCore

/// The scripted first week. January 4, 2027 is a Monday.
final class FirstWeekTests: XCTestCase {
    var cal: Calendar = {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "America/Los_Angeles")!
        return c
    }()

    func at(_ day: Int, _ hour: Int, _ minute: Int = 0) -> Date {
        cal.date(from: DateComponents(year: 2027, month: 1, day: day, hour: hour, minute: minute))!
    }

    /// A hive whose intro ended on `day` at 10 am.
    func newHive(on day: Int = 4) -> GameState {
        var s = GameState(now: at(day, 9))
        s.advance(to: at(day, 10), calendar: cal)
        s.setIntro(step: 0, done: true)
        s.beginFirstWeek(now: at(day, 10), calendar: cal)
        return s
    }

    /// Opens the hive on `day` and shows whatever lesson is waiting.
    @discardableResult
    func open(_ s: inout GameState, _ day: Int, _ hour: Int = 10) -> FirstWeekDay? {
        s.advance(to: at(day, hour), calendar: cal)
        let lesson = s.firstWeekLesson
        if let lesson { s.markFirstWeekSeen(lesson, now: at(day, hour)) }
        return lesson
    }

    func testHivesWithoutAFirstWeekHaveEverything() throws {
        var s = GameState(now: at(4, 9))
        s.setIntro(step: 0, done: true)
        XCTAssertFalse(s.firstWeekActive)
        for feature in FirstWeekFeature.allCases { XCTAssertTrue(s.unlocked(feature)) }
        XCTAssertNil(s.firstWeekLesson)

        // A save from before the first week existed loads, and has everything too.
        var json = try XCTUnwrap(JSONSerialization.jsonObject(with: JSONEncoder().encode(newHive())) as? [String: Any])
        json.removeValue(forKey: "firstWeek")
        let old = try JSONDecoder().decode(GameState.self, from: JSONSerialization.data(withJSONObject: json))
        XCTAssertNil(old.firstWeek)
        XCTAssertTrue(old.unlocked(.raids))
    }

    func testDayOneIsTheIntroAndHidesTheRest() {
        let s = newHive()
        XCTAssertTrue(s.firstWeekActive)
        XCTAssertEqual(s.firstWeek?.day, .building)
        XCTAssertNil(s.firstWeekLesson)
        XCTAssertEqual(s.firstWeekNext, .dance)
        for feature in FirstWeekFeature.allCases { XCTAssertFalse(s.unlocked(feature), "\(feature)") }
    }

    func testOneNewThingADay() {
        var s = newHive()
        // Later the same day nothing new opens. The game day runs until 4 am.
        XCTAssertNil(open(&s, 4, 23))
        XCTAssertNil(open(&s, 5, 3))
        let order: [FirstWeekDay] = [.dance, .receivers, .scout, .raidWarning, .weeklyGoal, .season]
        for (i, day) in order.enumerated() {
            s.advance(to: at(5 + i, 9), calendar: cal)
            XCTAssertEqual(s.firstWeekLesson, day)
            XCTAssertTrue(s.unlocked(day.unlocks!))
            if let later = FirstWeekDay(rawValue: day.rawValue + 1)?.unlocks { XCTAssertFalse(s.unlocked(later)) }
            XCTAssertEqual(open(&s, 5 + i), day)
        }
        XCTAssertFalse(s.firstWeekActive)
        XCTAssertNotNil(s.firstWeek?.finishedAt)
        XCTAssertNil(s.firstWeekLesson)
        XCTAssertNil(s.firstWeekNext)
    }

    func testADayAwaySkipsNothing() {
        var s = newHive()
        XCTAssertEqual(open(&s, 5), .dance)
        // Four days away: the next day opened is still day 3.
        XCTAssertEqual(open(&s, 9), .receivers)
        XCTAssertEqual(open(&s, 10), .scout)
    }

    func testALessonNotShownHoldsTheWeek() {
        var s = newHive()
        s.advance(to: at(5, 9), calendar: cal)
        XCTAssertEqual(s.firstWeekLesson, .dance)
        // The hive moved on (in the background, say) but nobody saw the lesson.
        s.advance(to: at(7, 9), calendar: cal)
        XCTAssertEqual(s.firstWeekLesson, .dance)
        XCTAssertFalse(s.unlocked(.colony))
    }

    func testNoDancesBeforeTheirDay() {
        var s = newHive()
        let task = s.addTask(title: "Run", now: at(4, 10), calendar: cal)
        _ = s.tick(task.id, now: at(4, 11), tripMinutes: 20, calendar: cal)
        s.advance(to: at(4, 12), calendar: cal)
        XCTAssertTrue(s.openDances(now: at(4, 12)).isEmpty)

        open(&s, 5)
        let next = s.addTask(title: "Read", now: at(5, 10), calendar: cal)
        _ = s.tick(next.id, now: at(5, 11), tripMinutes: 20, calendar: cal)
        s.advance(to: at(5, 12), calendar: cal)
        XCTAssertEqual(s.openDances(now: at(5, 12)).count, 1)
    }

    func testDanceDayErrandBringsADanceOnce() {
        var s = newHive()
        XCTAssertNil(s.sendFirstWeekErrand(.dance, now: at(4, 12)), "not before its day")
        open(&s, 5)
        let nectar = s.nectar
        let trip = s.sendFirstWeekErrand(.dance, now: at(5, 10))
        XCTAssertNotNil(trip)
        XCTAssertNil(s.sendFirstWeekErrand(.dance, now: at(5, 10)))
        s.advance(to: at(5, 10, 1), calendar: cal)
        XCTAssertEqual(s.openDances(now: at(5, 10, 1)).count, 1)
        XCTAssertGreaterThan(s.nectar + s.honey, nectar)
        XCTAssertNil(s.sendFirstWeekErrand(.receivers, now: at(5, 10, 2)))
    }

    func testScoutDayErrandFindsANewPatch() {
        var s = newHive()
        open(&s, 5); open(&s, 6); open(&s, 7)
        let known = s.meadowNow.found.count
        XCTAssertNotNil(s.sendFirstWeekErrand(.scout, now: at(7, 10)))
        s.advance(to: at(7, 10, 1), calendar: cal)
        XCTAssertEqual(s.meadowNow.found.count, known + 1)
        let dance = s.openDances(now: at(7, 10, 1)).last
        XCTAssertEqual(dance?.isNewPatch, true)
        XCTAssertEqual(dance?.scout, s.firstWeekScout.name)
    }

    func testReceiversDayOpensTheGuideEntry() {
        var s = newHive()
        open(&s, 5); open(&s, 6)
        XCTAssertTrue(s.hasDiscovered(BeeRole.receiver.guideID))
    }

    func testFirstWaspsComeOnDayFiveWhateverTheWeekday() {
        // The intro ended on a Monday, so day 5 is a Friday: past the usual Wednesday sighting.
        var s = newHive()
        for day in 5...7 { open(&s, day) }
        XCTAssertNil(s.raidComing, "no wasps before their day, not even on Wednesday")
        s.advance(to: at(8, 9), calendar: cal)
        let raid = s.raidComing
        XCTAssertNotNil(raid)
        XCTAssertEqual(raid?.landsAt, at(10, 17))
        XCTAssertTrue(s.plannedAlerts(now: at(8, 9), calendar: cal).contains { $0.id.hasPrefix("raid-") })
        open(&s, 8); open(&s, 9); open(&s, 10)
        XCTAssertNotNil(s.raidComing)
        s.advance(to: at(10, 18), calendar: cal)
        XCTAssertNil(s.raidComing)
        XCTAssertNotNil(s.raidToShow)
        XCTAssertEqual(s.week?.raidSettled, true)
    }

    func testFirstWaspsSurviveMonday() {
        // The intro ended on a Wednesday, so the wasps are sighted on Sunday and land on Tuesday.
        var s = newHive(on: 6)
        for day in 7...9 { open(&s, day) }
        s.advance(to: at(10, 9), calendar: cal)
        XCTAssertEqual(s.raidComing?.landsAt, at(12, 17))
        open(&s, 10)
        open(&s, 11)
        XCTAssertEqual(s.week?.start, "2027-01-11")
        XCTAssertEqual(s.raidComing?.landsAt, at(12, 17), "still coming after the week turned")
        s.advance(to: at(12, 18), calendar: cal)
        XCTAssertNotNil(s.raidToShow)
        // That was this week's raid: no second one on Wednesday.
        open(&s, 12)
        s.advance(to: at(13, 10), calendar: cal)
        XCTAssertNil(s.raidComing)
    }

    func testNoSightingAlertInTheFirstWeek() {
        var s = newHive()
        s.createdAt = at(4, 9).addingTimeInterval(-10 * 86400)
        s.advance(to: at(5, 9), calendar: cal)
        XCTAssertFalse(s.plannedAlerts(now: at(5, 9), calendar: cal).contains { $0.id.hasPrefix("wasps-") })
    }

    func testFirstGoalIsSmallAndWaitsForItsDay() {
        var s = newHive()
        for day in 5...8 { open(&s, day) }
        XCTAssertTrue(s.goalOffers(now: at(8, 12), calendar: cal).isEmpty)
        XCTAssertFalse(s.pickGoal(.small, now: at(8, 12), calendar: cal))
        open(&s, 9)
        let offers = s.goalOffers(now: at(9, 12), calendar: cal)
        XCTAssertEqual(offers.count, 3)
        let kind = GameState.goalKind(inWeekOf: at(9, 12), calendar: cal)
        XCTAssertEqual(offers.first?.target, FirstWeekBalance.goalTarget(kind, .small))
        XCTAssertTrue(offers.first?.reachable ?? false, "a small goal can be reached even on a Saturday")
        XCTAssertTrue(s.pickGoal(.small, now: at(9, 12), calendar: cal))
        // After the first week, goals are their usual size.
        open(&s, 10)
        s.advance(to: at(11, 9), calendar: cal)
        XCTAssertEqual(s.goalOffers(now: at(11, 9), calendar: cal).first?.target, GoalBalance.target(GameState.goalKind(inWeekOf: at(11, 9), calendar: cal), .small))
    }

    func testEveryFirstGoalPaysMoreThanTheOneBefore() {
        var s = newHive()
        for day in 5...9 { open(&s, day) }
        let offers = s.goalOffers(now: at(9, 12), calendar: cal)
        XCTAssertEqual(offers.map(\.jelly), [1, 1, 2])
        XCTAssertEqual(offers.map(\.honey), [0, 30, 60])

        XCTAssertTrue(s.pickGoal(.medium, now: at(9, 12), calendar: cal))
        XCTAssertEqual(s.week?.goal?.honey, 30)
        let jelly = s.royalJelly
        s.honey = 100
        // Whatever the week counts, the target is now reached.
        s.week?.goal?.target = 0
        s.payGoalIfMet(now: at(9, 12), calendar: cal)
        s.payGoalIfMet(now: at(9, 12), calendar: cal)
        XCTAssertEqual(s.royalJelly, jelly + 1)
        XCTAssertEqual(s.honey, 130)
    }

    func testFinishingPaysOnce() {
        var s = newHive()
        for day in 5...9 { open(&s, day) }
        let jelly = s.royalJelly
        s.advance(to: at(10, 9), calendar: cal)
        s.markFirstWeekSeen(.season, now: at(10, 9))
        s.markFirstWeekSeen(.season, now: at(10, 9))
        XCTAssertEqual(s.royalJelly, jelly + FirstWeekBalance.finishJelly)
        for feature in FirstWeekFeature.allCases { XCTAssertTrue(s.unlocked(feature)) }
    }

    func testMorningAlertSaysSomethingNewIsWaiting() {
        var s = newHive()
        let morning = s.plannedAlerts(now: at(4, 12), calendar: cal).first { $0.id.hasPrefix("morning-") }
        XCTAssertEqual(morning?.title, "Hunee has something new")
        for day in 5...10 { open(&s, day) }
        let later = s.plannedAlerts(now: at(10, 12), calendar: cal).first { $0.id.hasPrefix("morning-") }
        XCTAssertEqual(later?.title, "The hive is waking up")
    }

    func testSavedAndLoaded() throws {
        var s = newHive()
        open(&s, 5)
        s.sendFirstWeekErrand(.dance, now: at(5, 10))
        let copy = try JSONDecoder().decode(GameState.self, from: JSONEncoder().encode(s))
        XCTAssertEqual(copy.firstWeek, s.firstWeek)
    }
}
