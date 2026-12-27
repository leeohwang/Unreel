import XCTest
@testable import NectarCore

/// The welcome back after a few hours away. January 4, 2027 is a Monday.
final class AwayTests: XCTestCase {
    var cal: Calendar = {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "America/Los_Angeles")!
        return c
    }()

    func at(_ day: Int, _ hour: Int, _ minute: Int = 0) -> Date {
        cal.date(from: DateComponents(year: 2027, month: 1, day: day, hour: hour, minute: minute))!
    }

    /// A hive past its intro that was last open at `date`.
    func hive(openAt date: Date) -> GameState {
        var s = GameState(now: cal.date(from: DateComponents(year: 2026, month: 12, day: 28, hour: 9))!)
        s.setIntro(step: 0, done: true)
        s.noteOpened(now: s.clock)
        // Opened every day on the way there, so it never clusters.
        while s.clock < date {
            let next = min(date, s.clock.addingTimeInterval(86400))
            s.advance(to: next, calendar: cal)
            s.noteOpened(now: next)
        }
        return s
    }

    func news(_ s: inout GameState, at now: Date) -> AwayNews? {
        let before = s
        let events = s.advance(to: now, calendar: cal)
        return s.awayNews(since: before, events: events, now: now)
    }

    func testShortAbsenceIsNoNews() {
        var s = hive(openAt: at(5, 12))
        s.nectar = 50
        XCTAssertNil(news(&s, at: at(5, 13, 59)))
    }

    func testAddsUpWhatHappened() throws {
        var s = hive(openAt: at(5, 12))
        s.nectar = 50
        let honeyBefore = s.waiting(.honey)
        s.trips = [ForagerTrip(scout: "Sage", nectar: 30, leftAt: at(5, 12), returnsAt: at(5, 13), taskTitle: "Run"),
                   ForagerTrip(scout: "Clover", nectar: 12, leftAt: at(5, 12), returnsAt: at(5, 14), taskTitle: "Read")]
        let chamber = try XCTUnwrap(s.structures.first { $0.kind == .nectarCells })
        s.builds = [Build(structureID: chamber.id, kind: .nectarCells, toLevel: 2, startedAt: at(5, 12), totalWork: 60, remainingWork: 60)]
        let news = try XCTUnwrap(news(&s, at: at(5, 15)))
        XCTAssertEqual(news.since, at(5, 12))
        XCTAssertEqual(news.nectar, 42, accuracy: 0.001)
        XCTAssertEqual(news.builds, [.init(kind: .nectarCells, level: 2)])
        XCTAssertGreaterThan(news.honey, 0)
        XCTAssertEqual(news.honey, s.waiting(.honey) - honeyBefore, accuracy: 0.001)
        XCTAssertFalse(news.isEmpty)
    }

    func testQuietHoursAreEmpty() throws {
        var s = hive(openAt: at(5, 12))
        s.nectar = 0
        s.pollen = 0
        XCTAssertTrue(try XCTUnwrap(news(&s, at: at(5, 15))).isEmpty)
    }

    func testWinterHasItsOwnWelcome() {
        var s = hive(openAt: at(5, 12))
        XCTAssertNil(news(&s, at: at(9, 12)))
        XCTAssertTrue(s.isWintering)
        XCTAssertTrue(s.hiveEvents(now: at(9, 12), calendar: cal).isEmpty)
    }

    func testNoNewsDuringTheIntro() {
        var s = GameState(now: at(5, 9))
        s.noteOpened(now: at(5, 9))
        XCTAssertNil(news(&s, at: at(5, 18)))
    }

    func testSightedWaspsAreNewsAndAnEvent() throws {
        var s = hive(openAt: at(6, 8))
        s.nectar = 0
        s.pollen = 0
        let news = try XCTUnwrap(news(&s, at: at(6, 11)))
        XCTAssertTrue(news.waspsSighted)
        XCTAssertFalse(news.isEmpty)
        XCTAssertEqual(s.hiveEvents(now: at(6, 11), calendar: cal), [HiveEvent(kind: .wasps(count: 4), endsAt: at(9, 17))])
        // They are only sighted once.
        s.noteOpened(now: at(6, 11))
        XCTAssertEqual(self.news(&s, at: at(6, 15))?.waspsSighted, false)
    }

    func testSundayFlowEndsWithTheDay() {
        let s = hive(openAt: at(10, 12))
        XCTAssertEqual(s.hiveEvents(now: at(10, 12), calendar: cal), [HiveEvent(kind: .nectarFlow(times: 2), endsAt: at(11, 4))])
    }

    func testSeasonShowsWhenItOpensAndInItsLastWeek() {
        func season(_ date: Date) -> HiveEvent? {
            hive(openAt: date).hiveEvents(now: date, calendar: cal).first { $0.id == "season" }
        }
        XCTAssertNotNil(season(at(1, 12)))
        XCTAssertNil(season(at(12, 12)))
        XCTAssertNil(season(at(24, 12)))
        XCTAssertEqual(season(at(25, 12))?.endsAt, cal.date(from: DateComponents(year: 2027, month: 2, day: 1, hour: 4)))
    }
}
