import XCTest
@testable import NectarCore

/// The focus timer, photo proof, skipping a habit, and the Journal Comb's collection.
final class ProofTests: XCTestCase {
    var cal: Calendar = {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "America/Los_Angeles")!
        return c
    }()

    func at(_ day: Int, _ hour: Int, _ minute: Int = 0, month: Int = 1) -> Date {
        cal.date(from: DateComponents(year: 2027, month: month, day: day, hour: hour, minute: minute))!
    }

    func testProvenTaskCannotBeTicked() {
        var s = GameState(now: at(5, 8))
        let t = s.addProvenTask(title: "Read", proof: .focus(minutes: 25), now: at(5, 8), calendar: cal)
        XCTAssertEqual(t.confirm, .proven)
        XCTAssertEqual(s.tick(t.id, now: at(5, 10), calendar: cal), .needsProof)
        XCTAssertFalse(s.tasks[0].isDone)
    }

    func testFocusWithLockPaysDoubleAsOfTheEnd() {
        var s = GameState(now: at(5, 8))
        s.bees = 0
        let t = s.addProvenTask(title: "Read", proof: .focus(minutes: 25), now: at(5, 8), calendar: cal)
        XCTAssertNil(s.startFocus(t.id, locked: true, now: at(5, 9), calendar: cal))
        XCTAssertEqual(s.startFocus(t.id, locked: true, now: at(5, 9, 1), calendar: cal), .focusRunning)
        // With the lock, leaving Nectar is fine.
        s.focusLeftApp(now: at(5, 9, 1))
        XCTAssertEqual(s.finishFocus(now: at(5, 9, 10), calendar: cal), .notYet(until: at(5, 9, 25)))
        s.focusCameBack(now: at(5, 11))
        guard case .sent(let trip) = s.finishFocus(now: at(5, 11), tripMinutes: 20, calendar: cal) else { return XCTFail() }
        XCTAssertEqual(trip.nectar, 40)
        XCTAssertEqual(s.tasks[0].completedAt, at(5, 9, 25))
        XCTAssertEqual(s.streak.count, 1)
        XCTAssertNil(s.focus)
    }

    func testFocusBreaksWhenTheLockComesOffOrNectarIsLeft() {
        var s = GameState(now: at(5, 8))
        let t = s.addProvenTask(title: "Read", proof: .focus(minutes: 15), now: at(5, 8), calendar: cal)
        s.startFocus(t.id, locked: true, now: at(5, 9), calendar: cal)
        XCTAssertEqual(s.finishFocus(now: at(5, 9, 20), lockHeld: false, calendar: cal), .broken)
        XCTAssertFalse(s.tasks[0].isDone)
        // Without the lock: a short look away is fine, a long one is not.
        s.startFocus(t.id, locked: false, now: at(5, 10), calendar: cal)
        s.focusLeftApp(now: at(5, 10, 1))
        s.focusCameBack(now: at(5, 10, 1).addingTimeInterval(40))
        XCTAssertEqual(s.focusStatus(now: at(5, 10, 5)), .running(until: at(5, 10, 15)))
        s.focusLeftApp(now: at(5, 10, 6))
        XCTAssertEqual(s.focusStatus(now: at(5, 10, 8)), .broken)
        XCTAssertEqual(s.finishFocus(now: at(5, 10, 30), calendar: cal), .broken)
        // Staying put pays.
        s.startFocus(t.id, locked: false, now: at(5, 11), calendar: cal)
        guard case .sent = s.finishFocus(now: at(5, 11, 15), tripMinutes: 20, calendar: cal) else { return XCTFail() }
    }

    func testFocusCollectedTheNextMorningStillCountsForItsDay() {
        var s = GameState(now: at(5, 8))
        let t = s.addProvenTask(title: "Read", proof: .focus(minutes: 30), now: at(5, 8), calendar: cal)
        s.startFocus(t.id, locked: true, now: at(5, 20), calendar: cal)
        s.advance(to: at(6, 9), calendar: cal)
        guard case .sent = s.finishFocus(now: at(6, 9), tripMinutes: 20, calendar: cal) else { return XCTFail() }
        XCTAssertEqual(s.streak.lastActionDay, "2027-01-05")
        s.advance(to: at(6, 9, 1), calendar: cal)
        XCTAssertTrue(s.trips.isEmpty)
        XCTAssertGreaterThan(s.nectar + s.honey, 120)
    }

    func testPhotoProof() {
        var s = GameState(now: at(5, 8))
        s.bees = 0
        let t = s.addProvenTask(title: "Tidy desk", proof: .photo, now: at(5, 8), calendar: cal)
        XCTAssertEqual(s.provePhoto(t.id, file: "a.jpg", now: at(5, 8, 5), calendar: cal), .blocked(.tooNew(until: at(5, 8, 15))))
        guard case .sent(let trip) = s.provePhoto(t.id, file: "a.jpg", now: at(5, 8, 20), tripMinutes: 20, calendar: cal) else { return XCTFail() }
        XCTAssertEqual(trip.nectar, 40)
        XCTAssertEqual(s.photosInUse, ["a.jpg"])
        XCTAssertEqual(s.provePhoto(t.id, file: "b.jpg", now: at(5, 9), calendar: cal), .blocked(.alreadyDone))
        // A plain task takes no photo, and the hive asleep takes none either.
        let plain = s.addTask(title: "Call", now: at(5, 9), calendar: cal)
        XCTAssertEqual(s.provePhoto(plain.id, file: "c.jpg", now: at(5, 10), calendar: cal), .blocked(.wrongKind))
        let late = s.addProvenTask(title: "Dishes", proof: .photo, now: at(5, 10), calendar: cal)
        XCTAssertEqual(s.provePhoto(late.id, file: "d.jpg", now: at(5, 23, 30), calendar: cal), .blocked(.hiveAsleep))
    }

    func testProvenHabitKeepsItsProofEachDay() {
        var s = GameState(now: at(5, 8))
        s.addProvenTask(title: "Read", proof: .focus(minutes: 15), repeats: true, now: at(5, 8), calendar: cal)
        s.advance(to: at(6, 9), calendar: cal)
        s.prepareDay(now: at(6, 9), calendar: cal)
        let task = s.tasks(on: "2027-01-06").first!
        XCTAssertEqual(task.confirm, .proven)
        XCTAssertEqual(s.proof(of: task), .focus(minutes: 15))
        XCTAssertNil(s.startFocus(task.id, locked: true, now: at(6, 9), calendar: cal))
    }

    func testSkippingAHabitKeepsItsRun() {
        var s = GameState(now: at(5, 8))
        s.bees = 0
        s.addTask(title: "Stretch", repeats: true, now: at(5, 8), calendar: cal)
        var pays: [Double] = []
        for d in 5...12 {
            s.advance(to: at(d, 9), calendar: cal)
            s.prepareDay(now: at(d, 9), calendar: cal)
            let today = GameState.day(of: at(d, 9), calendar: cal)
            let task = s.tasks(on: today).first!
            if d == 8 {
                XCTAssertTrue(s.skipHabit(taskID: task.id, now: at(d, 9), calendar: cal))
                s.prepareDay(now: at(d, 10), calendar: cal)
                XCTAssertTrue(s.tasks(on: today).isEmpty)
                XCTAssertEqual(s.skippedHabits(on: today).map(\.title), ["Stretch"])
                continue
            }
            guard case .sent(let trip) = s.tick(task.id, now: at(d, 9), tripMinutes: 20, calendar: cal) else { return XCTFail("day \(d)") }
            pays.append(trip.nectar)
        }
        // Seven kept days with one skipped day between them: the week bonus lands on the seventh.
        XCTAssertEqual(pays.count, 7)
        XCTAssertEqual(pays.last, 80)
        XCTAssertEqual(s.habits[0].run, 7)
    }

    func testSkippingAndBringingBackKeepsThePayAndTheWait() {
        var s = GameState(now: at(6, 8))
        let task = s.addTask(title: "Stretch", repeats: true, now: at(6, 9), calendar: cal)
        XCTAssertTrue(s.skipHabit(taskID: task.id, now: at(6, 9), calendar: cal))
        s.unskipHabit(s.habits[0].id, now: at(6, 9), calendar: cal)
        XCTAssertEqual(s.tasks(on: task.day), [task])
        XCTAssertEqual(s.tickBlock(s.tasks[0], now: at(6, 9), calendar: cal),
                       .tooNew(until: at(6, 9).addingTimeInterval(Balance.minAgeBeforeTick)))
    }

    func testUnskipBringsTheTaskBack() {
        var s = GameState(now: at(5, 8))
        s.bees = 0
        s.addTask(title: "Stretch", repeats: true, now: at(5, 8), calendar: cal)
        guard case .sent = s.tick(s.tasks[0].id, now: at(5, 9), tripMinutes: 20, calendar: cal) else { return XCTFail() }
        s.advance(to: at(6, 9), calendar: cal)
        s.prepareDay(now: at(6, 9), calendar: cal)
        let task = s.tasks(on: "2027-01-06").first!
        XCTAssertTrue(s.skipHabit(taskID: task.id, now: at(6, 9), calendar: cal))
        XCTAssertEqual(s.habits[0].lastDoneDay, "2027-01-06")
        s.unskipHabit(s.habits[0].id, now: at(6, 10), calendar: cal)
        XCTAssertEqual(s.habits[0].lastDoneDay, "2027-01-05")
        let back = s.tasks(on: "2027-01-06").first!
        guard case .sent = s.tick(back.id, now: at(6, 10), tripMinutes: 20, calendar: cal) else { return XCTFail() }
        XCTAssertEqual(s.habits[0].run, 2)
        // A one-off task can't be skipped.
        let one = s.addTask(title: "Call", now: at(6, 10), calendar: cal)
        XCTAssertFalse(s.skipHabit(taskID: one.id, now: at(6, 10), calendar: cal))
    }

    func testFullMonthEarnsAFrameOnce() {
        var s = GameState(now: at(1, 8))
        XCTAssertEqual(GameState.days(inMonth: "2027-02", calendar: cal).count, 28)
        for d in 1...30 {
            s.honey = 500
            s.advance(to: at(d, 21), calendar: cal)
            _ = s.sealJournal(wentWell: "ok", gotInTheWay: "", now: at(d, 21), tripMinutes: 20, calendar: cal)
            XCTAssertTrue(s.awardCombFrames(now: at(d, 21), calendar: cal).isEmpty)
        }
        XCTAssertEqual(s.combProgress(month: "2027-01", calendar: cal), .init(sealed: 30, needed: 31, canEarn: true))
        let jelly = s.royalJelly
        s.advance(to: at(31, 21), calendar: cal)
        _ = s.sealJournal(wentWell: "ok", gotInTheWay: "", now: at(31, 21), tripMinutes: 20, calendar: cal)
        let jellyAfterSeal = s.royalJelly
        XCTAssertEqual(s.awardCombFrames(now: at(31, 21), calendar: cal).map(\.month), ["2027-01"])
        XCTAssertEqual(s.royalJelly, jellyAfterSeal + 2)
        XCTAssertGreaterThanOrEqual(jellyAfterSeal, jelly)
        XCTAssertTrue(s.awardCombFrames(now: at(31, 22), calendar: cal).isEmpty)
        XCTAssertEqual(Season.of(month: "2027-01"), .winter)
        XCTAssertFalse(s.combFrames[0].seen)
        s.markCombFramesSeen()
        XCTAssertTrue(s.combFrames[0].seen)
    }

    func testHiveBornMidMonth() {
        // Born on the 10th: the 22 days from then on fill the month.
        var s = GameState(now: at(10, 8))
        XCTAssertEqual(s.combProgress(month: "2027-01", calendar: cal), .init(sealed: 0, needed: 22, canEarn: true))
        // Born on the 25th: too little of the month left for a frame.
        s = GameState(now: at(25, 8))
        XCTAssertFalse(s.combProgress(month: "2027-01", calendar: cal).canEarn)
    }

    func testDayRecordsOutliveTheTasks() {
        var s = GameState(now: at(5, 8))
        let t = s.addProvenTask(title: "Tidy desk", proof: .photo, now: at(5, 8), calendar: cal)
        _ = s.provePhoto(t.id, file: "a.jpg", now: at(5, 9), tripMinutes: 20, calendar: cal)
        s.addTask(title: "Call", now: at(5, 9), calendar: cal)
        s.vigor = Vigor(level: .thriving, day: "2027-01-05", score: 80)
        s.noteNight(SleepSummary(source: .health, bedtime: at(4, 23), wake: at(5, 7), asleepSeconds: 7.5 * 3600), now: at(5, 8), calendar: cal)
        s.keepRecords(now: at(5, 12), calendar: cal)
        XCTAssertEqual(s.dayRecord(on: "2027-01-05")?.vigor, .thriving)
        XCTAssertNil(s.dayRecord(on: "2027-01-05")?.tasks)
        s.keepRecords(now: at(6, 9), calendar: cal)
        s.prepareDay(now: at(6, 9, month: 3), calendar: cal)
        XCTAssertTrue(s.tasks.isEmpty)
        let record = s.dayRecord(on: "2027-01-05")!
        XCTAssertEqual(record.tasks?.map(\.title), ["Tidy desk", "Call"])
        XCTAssertEqual(record.tasks?.first?.proof, .photo)
        XCTAssertEqual(record.asleepSeconds, 7.5 * 3600)
    }

    func testSaveFromBeforeProofsStillLoads() throws {
        var s = GameState(now: at(5, 8))
        s.addTask(title: "Stretch", repeats: true, now: at(5, 8), calendar: cal)
        let data = try JSONEncoder().encode(s)
        // Strip everything this phase added, as an older build would have written it.
        var json = try JSONSerialization.jsonObject(with: data) as! [String: Any]
        json["records"] = nil
        json["tasks"] = (json["tasks"] as! [[String: Any]]).map { var t = $0; t["proof"] = nil; return t }
        json["habits"] = (json["habits"] as! [[String: Any]]).map { var h = $0; h["proof"] = nil; return h }
        let old = try JSONDecoder().decode(GameState.self, from: JSONSerialization.data(withJSONObject: json))
        XCTAssertEqual(old.tasks.count, 1)
        XCTAssertNil(old.records)
        // And a save with everything in it comes back the same.
        let t = s.addProvenTask(title: "Read", proof: .focus(minutes: 25), now: at(5, 8), calendar: cal)
        s.startFocus(t.id, locked: false, now: at(5, 9), calendar: cal)
        let again = try JSONDecoder().decode(GameState.self, from: JSONEncoder().encode(s))
        XCTAssertEqual(again.focus, s.focus)
        XCTAssertEqual(again.tasks, s.tasks)
    }
}
