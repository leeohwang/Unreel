import XCTest
@testable import NectarCore

final class MeadowTests: XCTestCase {
    var cal: Calendar = {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "America/Los_Angeles")!
        return c
    }()

    func at(_ day: Int, _ hour: Int, _ minute: Int = 0) -> Date {
        cal.date(from: DateComponents(year: 2027, month: 1, day: day, hour: hour, minute: minute))!
    }

    /// A hive past its intro, with one task ticked and the foragers due back at 10:00.
    func hiveWithTrip(roll: Int = 99) -> (GameState, ForagerTrip) {
        var s = GameState(now: at(5, 9))
        s.setIntro(step: 0, done: true)
        let task = s.addTask(title: "Read", now: at(5, 9), calendar: cal)
        guard case .sent(var trip) = s.tick(task.id, now: at(5, 9, 30), tripMinutes: 30, calendar: cal) else { fatalError() }
        // Pin the destination, which is otherwise random.
        trip.patchID = s.pickPatch(for: trip.scout, roll: roll)
        s.trips = [trip]
        return (s, trip)
    }

    func testMeadowIsTheSameForTheSameSeedAndWellSpread() {
        let a = Meadow(seed: 42, now: at(5, 9)), b = Meadow(seed: 42, now: at(5, 9))
        XCTAssertEqual(a.patches.map(\.bearing), b.patches.map(\.bearing))
        XCTAssertEqual(a.patches.count, 12)
        XCTAssertEqual(Set(a.patches.map(\.flower)).count, 12)
        XCTAssertEqual(a.found.count, 3)
        for seed in 0..<50 {
            let m = Meadow(seed: UInt64(seed), now: at(5, 9))
            for p in m.patches { XCTAssertTrue(Balance.patchDistance.contains(p.distance)) }
            // The three starting patches can always be told apart by direction alone.
            let f = m.found
            for i in 0..<3 { for j in (i + 1)..<3 { XCTAssertGreaterThan(Compass.gap(f[i].bearing, f[j].bearing), 90) } }
            // No two patches anywhere sit on top of each other.
            for i in 0..<12 { for j in (i + 1)..<12 { XCTAssertGreaterThan(Compass.gap(m.patches[i].bearing, m.patches[j].bearing), 10) } }
        }
    }

    func testSunAndCompass() {
        XCTAssertEqual(Sun.bearing(at: at(5, 6), calendar: cal), 90)
        XCTAssertEqual(Sun.bearing(at: at(5, 12), calendar: cal), 180)
        XCTAssertEqual(Sun.bearing(at: at(5, 18), calendar: cal), 270)
        XCTAssertEqual(Compass.word(for: 135), "southeast")
        XCTAssertEqual(Compass.word(for: 350), "north")
        XCTAssertEqual(Compass.gap(350, 20), 30)
    }

    func testScoutComesHomeAndDances() {
        var (s, trip) = hiveWithTrip()
        XCTAssertNotNil(trip.patchID)
        XCTAssertTrue(s.openDances(now: at(5, 9, 59)).isEmpty)
        s.advance(to: at(5, 10), calendar: cal)
        let dances = s.openDances(now: at(5, 10))
        XCTAssertEqual(dances.count, 1)
        let dance = dances[0]
        XCTAssertEqual(dance.scout, trip.scout)
        XCTAssertEqual(dance.patchID, trip.patchID)
        XCTAssertEqual(dance.choices.count, 3)
        XCTAssertTrue(dance.choices.contains(dance.patchID))
        XCTAssertEqual(dance.sunBearing, 150)
        XCTAssertEqual(dance.wobble, 10) // no sleep reading yet
        XCTAssertEqual(dance.bonus, 5) // a quarter of 21, rounded
        // The trip's nectar is home whether or not the dance is read.
        XCTAssertEqual(s.nectar, 21, accuracy: 0.01)
        XCTAssertEqual(s.record(of: trip.scout).trips, 1)
        XCTAssertEqual(s.meadow?.patch(dance.patchID)?.visits, 1)
        // She stops at the end of the game day.
        XCTAssertEqual(s.openDances(now: at(6, 3, 59)).count, 1)
        XCTAssertTrue(s.openDances(now: at(6, 4)).isEmpty)
        XCTAssertEqual(s.readDance(dance.id, pick: dance.patchID, now: at(6, 4), calendar: cal), .gone)
    }

    func testReadingRightPaysAndWrongDoesNot() {
        var (s, trip) = hiveWithTrip()
        s.advance(to: at(5, 10), calendar: cal)
        var wrong = s
        let dance = s.openDances(now: at(5, 10))[0]

        XCTAssertEqual(s.readDance(dance.id, pick: dance.patchID, now: at(5, 10), calendar: cal), .right(bonus: 5))
        XCTAssertEqual(s.nectar, 26, accuracy: 0.01)
        XCTAssertTrue(s.openDances(now: at(5, 10)).isEmpty)
        XCTAssertEqual(s.record(of: trip.scout).readRight, 1)
        XCTAssertEqual(s.readDance(dance.id, pick: dance.patchID, now: at(5, 10), calendar: cal), .gone)

        let other = dance.choices.first { $0 != dance.patchID }!
        XCTAssertEqual(wrong.readDance(dance.id, pick: other, now: at(5, 10), calendar: cal), .wrong(answer: dance.patchID))
        XCTAssertEqual(wrong.nectar, 21, accuracy: 0.01)
        XCTAssertEqual(wrong.record(of: trip.scout).dancesRead, 1)
        XCTAssertEqual(wrong.record(of: trip.scout).readRight, 0)
    }

    func testReadingADanceKeepsTheStreak() {
        var (s, _) = hiveWithTrip()
        s.advance(to: at(5, 10), calendar: cal)
        // Pretend the tick was not a deliberate action today (as with a measured task).
        s.streak = Streak()
        let dance = s.openDances(now: at(5, 10))[0]
        s.readDance(dance.id, pick: dance.choices[0], now: at(5, 10), calendar: cal)
        XCTAssertEqual(s.streak.count, 1)
    }

    func testNewPatchGoesOnTheMap() {
        var (s, trip) = hiveWithTrip(roll: 0) // a roll under the new patch chance
        let target = s.meadow!.patch(trip.patchID!)!
        XCTAssertFalse(target.isFound)
        s.advance(to: at(5, 10), calendar: cal)
        let dance = s.openDances(now: at(5, 10))[0]
        XCTAssertTrue(dance.isNewPatch)
        XCTAssertEqual(s.meadow?.found.count, 4)
        XCTAssertEqual(s.meadow?.patch(target.id)?.foundBy, trip.scout)
        XCTAssertEqual(s.record(of: trip.scout).patchesFound, 1)
    }

    func testBetterSleepGivesAStraighterDance() {
        XCTAssertLessThan(Balance.danceWobble(.peak), Balance.danceWobble(.thriving))
        XCTAssertLessThan(Balance.danceWobble(.thriving), Balance.danceWobble(.steady))
        XCTAssertLessThan(Balance.danceWobble(.steady), Balance.danceWobble(.resting))
        var (s, _) = hiveWithTrip()
        s.vigor = Vigor(level: .peak, day: "2027-01-05", score: 95)
        s.advance(to: at(5, 10), calendar: cal)
        XCTAssertEqual(s.openDances(now: at(5, 10))[0].wobble, 2)
    }

    func testChoicesCanBeToldApart() {
        for seed in 0..<50 {
            var m = Meadow(seed: UInt64(seed), now: at(5, 9))
            for i in m.patches.indices { m.patches[i].foundAt = at(5, 9) }
            for truth in m.patches {
                let ids = GameState.choices(for: truth, in: m, wobble: 18)
                XCTAssertEqual(Set(ids).count, 3)
                XCTAssertTrue(ids.contains(truth.id))
                for id in ids where id != truth.id {
                    XCTAssertGreaterThanOrEqual(Compass.gap(m.patch(id)!.bearing, truth.bearing), 61)
                }
            }
        }
    }

    func testNoDancesDuringTheIntro() {
        var s = GameState(now: at(5, 9))
        let task = s.addTask(title: "Read", now: at(5, 9), calendar: cal)
        XCTAssertNotNil(s.introTick(task.id, now: at(5, 9), calendar: cal))
        s.advance(to: at(5, 9, 1), calendar: cal)
        XCTAssertTrue(s.openDances(now: at(5, 9, 1)).isEmpty)
        XCTAssertNil(s.meadow)
    }

    func testOnlyTheLatestDancesAreKept() {
        var s = GameState(now: at(5, 9))
        s.setIntro(step: 0, done: true)
        for i in 0..<6 {
            s.trips.append(ForagerTrip(scout: "Juniper", nectar: 10, leftAt: at(5, 9), returnsAt: at(5, 10, i), taskTitle: "t\(i)"))
        }
        s.advance(to: at(5, 11), calendar: cal)
        XCTAssertEqual(s.openDances(now: at(5, 11)).map(\.taskTitle), ["t2", "t3", "t4", "t5"])
    }

    func testTrembleCauseAndAlert() {
        var s = GameState(now: at(5, 9))
        s.setIntro(step: 0, done: true)
        XCTAssertNil(s.trembleCause)
        s.nectar = 140
        s.trips.append(ForagerTrip(scout: "Juniper", nectar: 60, leftAt: at(5, 9), returnsAt: at(5, 10), taskTitle: "t"))
        // 140 less an hour's ripening (15) plus 60 is over the 150 the cells hold.
        let start = s.trembleStart(after: at(5, 9), calendar: cal)
        XCTAssertEqual(start?.at, at(5, 10))
        XCTAssertEqual(start?.cause, .cellsFull)
        let alerts = s.plannedAlerts(now: at(5, 9), calendar: cal)
        XCTAssertEqual(alerts.first { $0.id.hasPrefix("tremble-") }?.fireAt, at(5, 10))

        s.advance(to: at(5, 10), calendar: cal)
        XCTAssertEqual(s.trembleCause, .cellsFull)
        // Already trembling: no second alert.
        XCTAssertNil(s.trembleStart(after: at(5, 10), calendar: cal))

        s.honey = s.honeyCap
        XCTAssertEqual(s.trembleCause, .honeyFull)

        // Room for everyone: nothing planned.
        var calm = GameState(now: at(5, 9))
        calm.trips.append(ForagerTrip(scout: "Juniper", nectar: 60, leftAt: at(5, 9), returnsAt: at(5, 10), taskTitle: "t"))
        XCTAssertNil(calm.trembleStart(after: at(5, 9), calendar: cal))
    }

    func testTripAlertNamesTheFlowerAndDirection() {
        let (s, trip) = hiveWithTrip()
        let patch = s.meadow!.patch(trip.patchID!)!
        let alert = s.plannedAlerts(now: at(5, 9, 31), calendar: cal).first { $0.id.hasPrefix("trip-") }
        XCTAssertEqual(alert?.title, "\(trip.scout) found \(patch.flower.name.lowercased()) to the \(patch.direction)")
    }

    func testSaveFromBeforeTheMeadowStillLoads() throws {
        var s = GameState(now: at(5, 9))
        s.trips.append(ForagerTrip(scout: "Juniper", nectar: 10, leftAt: at(5, 9), returnsAt: at(5, 10), taskTitle: "t"))
        var json = try JSONSerialization.jsonObject(with: JSONEncoder().encode(s)) as! [String: Any]
        json["meadow"] = nil
        var loaded = try JSONDecoder().decode(GameState.self, from: JSONSerialization.data(withJSONObject: json))
        XCTAssertNil(loaded.meadow)
        loaded.setIntro(step: 0, done: true)
        loaded.advance(to: at(5, 10), calendar: cal)
        // The old trip had no patch; the scout picks one as she lands.
        XCTAssertEqual(loaded.openDances(now: at(5, 10)).count, 1)
        // And the meadow round-trips once it exists.
        XCTAssertEqual(try JSONDecoder().decode(GameState.self, from: JSONEncoder().encode(loaded)), loaded)
    }
}
