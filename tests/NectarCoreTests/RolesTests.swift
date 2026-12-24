import XCTest
@testable import NectarCore

final class RolesTests: XCTestCase {
    var cal: Calendar = {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "America/Los_Angeles")!
        return c
    }()

    func at(_ day: Int, _ hour: Int, _ minute: Int = 0) -> Date {
        cal.date(from: DateComponents(year: 2027, month: 1, day: day, hour: hour, minute: minute))!
    }

    func testNewHiveHasEveryStartingJobFilled() {
        let s = GameState(now: at(5, 9))
        let r = s.roster(at: at(5, 9), calendar: cal)
        XCTAssertEqual(r.workers, 10)
        // No nursery, gallery or guard post yet: those bees forage instead.
        XCTAssertEqual(r.count(.nurse), 0)
        XCTAssertEqual(r.count(.builder), 3)
        XCTAssertEqual(r.count(.guardBee), 0)
        XCTAssertEqual(r.count(.forager), 7)
        XCTAssertFalse(r.isOpen(.guardBee))
    }

    func testChambersOpenJobsAndFullJobsSpillOver() {
        var s = GameState(now: at(5, 9))
        s.bees = 40
        s.placed?.append(Structure(kind: .broodNursery, level: 1, at: Hex(2, 2)))
        s.placed?.append(Structure(kind: .guardPost, level: 1, at: Hex(5, 5)))
        let r = s.roster(at: at(5, 9), calendar: cal)
        XCTAssertEqual(r.workers, 40)
        XCTAssertEqual(r.count(.nurse), 4)
        XCTAssertEqual(r.count(.builder), 3)
        XCTAssertEqual(r.count(.guardBee), 4)
        XCTAssertEqual(s.guardBees, 4)
        XCTAssertEqual(r.count(.scout), 0)
        XCTAssertEqual(r.count(.forager), 29)
    }

    func testBeesAgeThroughJobs() {
        var s = GameState(now: at(1, 9))
        s.bees = 0
        s.placed?.append(Structure(kind: .broodNursery, level: 1, at: Hex(2, 2)))
        s.placed?.append(Structure(kind: .guardPost, level: 1, at: Hex(5, 5)))
        s.placed?.append(Structure(kind: .ripeningGallery, level: 1, at: Hex(-2, -3)))
        s.advance(to: at(1, 10), calendar: cal)
        s.bees += 2
        s.noteHatched(2, at: at(1, 10), calendar: cal)
        func role(_ day: Int) -> BeeRole? {
            let r = s.roster(at: at(day, 12), calendar: cal)
            return BeeRole.allCases.first { r.count($0) == 2 }
        }
        XCTAssertEqual(role(1), .nurse)
        XCTAssertEqual(role(4), .nurse)
        XCTAssertEqual(role(5), .builder)
        XCTAssertEqual(role(10), .receiver)
        XCTAssertEqual(role(15), .guardBee)
        XCTAssertEqual(role(22), .forager)
        XCTAssertEqual(s.graduations(on: at(5, 12), calendar: cal).map(\.role), [.builder])
        XCTAssertEqual(s.graduations(on: at(22, 12), calendar: cal).map(\.count), [2])
        XCTAssertTrue(s.graduations(on: at(6, 12), calendar: cal).isEmpty)
    }

    func testOldSaveGetsAgesAndKeepsThem() throws {
        var s = GameState(now: at(5, 9))
        s.bees = 20
        XCTAssertNil(s.beeCohorts)
        let data = try JSONEncoder().encode(s)
        var loaded = try JSONDecoder().decode(GameState.self, from: data)
        loaded.advance(to: at(5, 10), calendar: cal)
        XCTAssertEqual(loaded.beeCohorts?.reduce(0) { $0 + $1.count }, 20)
        let before = loaded.beeCohorts
        loaded.advance(to: at(6, 10), calendar: cal)
        XCTAssertEqual(loaded.beeCohorts, before)
        XCTAssertEqual(loaded.bees, 20)
    }

    func testOldAgeNeverEmptiesTheHive() {
        var s = GameState(now: at(1, 9))
        s.bees = 30
        s.advance(to: at(1, 10), calendar: cal)
        var t = at(1, 10)
        for _ in 0..<80 { t = t.addingTimeInterval(86400); s.advance(to: t, calendar: cal) }
        XCTAssertEqual(s.bees, Balance.minBees)
        XCTAssertEqual(s.retiredSinceReport, 20)
        XCTAssertEqual(s.roster(at: t, calendar: cal).workers, Balance.minBees)
        XCTAssertTrue(s.hasDiscovered("life-span"))
    }

    func testHatchedBeesAreNurses() {
        var s = GameState(now: at(5, 9))
        s.placed?.append(Structure(kind: .broodNursery, level: 1, at: Hex(2, 2)))
        s.advance(to: at(5, 9, 1), calendar: cal)
        let nursesBefore = s.roster(at: at(5, 10), calendar: cal).count(.nurse)
        s.advance(to: at(5, 13), lockOnSince: at(5, 11), calendar: cal)
        s.collect(.pollen)
        s.advance(to: at(5, 14), calendar: cal)
        XCTAssertEqual(s.bees, 11)
        XCTAssertEqual(s.cohorts(at: at(5, 13), calendar: cal).last, BeeCohort(day: "2027-01-05", count: 2))
        XCTAssertEqual(s.roster(at: at(5, 14), calendar: cal).count(.nurse), nursesBefore + 1)
        XCTAssertTrue(s.hasDiscovered("life-egg"))
    }

    func testNightShiftSummaryAndColonyNews() {
        var s = GameState(now: at(5, 22))
        s.honey = 1000
        s.bees = 0
        s.lastReportDay = "2027-01-05"
        s.placed?.append(Structure(kind: .broodNursery, level: 1, at: Hex(2, 2)))
        s.advance(to: at(5, 22, 30), calendar: cal)
        XCTAssertTrue(s.putToBed(now: at(5, 22, 30), calendar: cal))
        let id = s.structures.first { $0.kind == .broodNursery }!.id
        s.placed = s.placed?.map { var x = $0; if x.kind == .queensChamber { x.level = 2 }; return x }
        XCTAssertNil(s.upgrade(id, now: at(5, 22, 30)))
        s.advance(to: at(5, 22, 31), calendar: cal)
        XCTAssertNotNil(s.nightNow(at: at(5, 22, 31)))
        s.advance(to: at(6, 7, 30), calendar: cal)
        let report = s.wake(now: at(6, 7, 30), sleep: nil, calendar: cal)
        XCTAssertEqual(report?.colony?.night?.finished, [.broodNursery])
        XCTAssertEqual(report?.colony?.night?.work ?? 0, 15 * 60, accuracy: 1)
        XCTAssertEqual(report?.colony?.night?.extra ?? 0, 7.5 * 60, accuracy: 1)
        XCTAssertTrue(s.hasDiscovered("behavior-round-the-clock"))
    }

    func testFieldGuide() {
        XCTAssertEqual(Set(FieldGuide.all.map(\.id)).count, FieldGuide.all.count)
        XCTAssertGreaterThanOrEqual(FieldGuide.all.count, 60)
        for role in BeeRole.allCases { XCTAssertNotNil(FieldGuide.entry(role.guideID), role.rawValue) }
        for kind in StructureKind.allCases where kind != .decoration { XCTAssertNotNil(FieldGuide.entry("hive-" + kind.rawValue), kind.rawValue) }
        var s = GameState(now: at(5, 9))
        s.advance(to: at(5, 9, 1), calendar: cal)
        XCTAssertTrue(s.hasDiscovered("role-forager"))
        XCTAssertFalse(s.hasDiscovered("role-guard"))
        XCTAssertTrue(s.discover("flower-clover", now: at(5, 10)))
        XCTAssertFalse(s.discover("flower-clover", now: at(5, 11)))
        XCTAssertFalse(s.discover("nonsense", now: at(5, 11)))
        XCTAssertTrue(s.unreadGuideIDs.contains("flower-clover"))
        s.markGuideRead(["flower-clover"])
        XCTAssertFalse(s.unreadGuideIDs.contains("flower-clover"))
    }
}
