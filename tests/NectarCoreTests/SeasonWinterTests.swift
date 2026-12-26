import XCTest
@testable import NectarCore

final class SeasonWinterTests: XCTestCase {
    var cal: Calendar = {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "America/Los_Angeles")!
        return c
    }()

    /// January 2027. The 4th is a Monday.
    func at(_ day: Int, _ hour: Int, _ minute: Int = 0, month: Int = 1) -> Date {
        cal.date(from: DateComponents(year: 2027, month: month, day: day, hour: hour, minute: minute))!
    }

    /// A hive past its intro, opened at `now`.
    func hive(_ now: Date) -> GameState {
        var s = GameState(now: now)
        s.setIntro(step: 0, done: true)
        s.advance(to: now.addingTimeInterval(1), calendar: cal)
        s.noteOpened(now: now.addingTimeInterval(1))
        return s
    }

    /// Adds a task planned ahead (so it can be ticked at once) and ticks it.
    @discardableResult
    func doTask(_ s: inout GameState, _ now: Date) -> GameState.TickResult {
        s.advance(to: now, calendar: cal)
        s.noteOpened(now: now)
        var task = s.addTask(title: "Read", now: now, calendar: cal)
        let i = s.tasks.firstIndex { $0.id == task.id }!
        s.tasks[i].plannedAhead = true
        task = s.tasks[i]
        s.lastTickAt = nil
        return s.tick(task.id, now: now, tripMinutes: 30, calendar: cal)
    }

    // MARK: Seasons

    func testSeasonOpensWithTheMonthsBloom() {
        var s = GameState(now: at(1, 9))
        s.advance(to: at(1, 10), calendar: cal)
        XCTAssertNil(s.season, "no season during the intro")
        s.setIntro(step: 0, done: true)
        s.advance(to: at(1, 11), calendar: cal)
        let p = s.seasonProgress(now: at(1, 11), calendar: cal)!
        XCTAssertEqual(p.id, "2027-01")
        XCTAssertEqual(p.bloom.key, "snowdrop")
        XCTAssertEqual(p.stepCost, 10)
        XCTAssertEqual(p.daysLeft, 30)
        XCTAssertTrue(s.hasDiscovered("flower-snowdrop"))
        for bloom in Bloom.all { XCTAssertNotNil(FieldGuide.entry(bloom.guideID), bloom.key) }
        XCTAssertEqual(Bloom.of(month: 1, southern: true).key, "linden")
        XCTAssertEqual(Bloom.of(month: 9, southern: true).key, "willow")
    }

    func testLateJoinersPayLessPerStep() {
        let s = hive(at(24, 9))
        // Eight days of 31 are left: 10 * 8 / 31, rounded up.
        XCTAssertEqual(s.season?.current?.stepCost, 3)
    }

    func testPlayEarnsPetalsAndStepsAreClaimed() {
        var s = hive(at(4, 9))
        XCTAssertEqual(doTask(&s, at(4, 10)).isSent, true)
        // A task (2) and the day's first action (3).
        XCTAssertEqual(s.season?.current?.petals, 5)
        doTask(&s, at(4, 11))
        XCTAssertEqual(s.season?.current?.petals, 7)
        s.advance(to: at(4, 20), calendar: cal)
        s.sealJournal(wentWell: "a", gotInTheWay: "b", now: at(4, 20), tripMinutes: 30, calendar: cal)
        XCTAssertEqual(s.season?.current?.petals, 10)
        var p = s.seasonProgress(now: at(4, 20), calendar: cal)!
        XCTAssertEqual(p.steps, 1)
        XCTAssertEqual(p.claimable, [1])
        XCTAssertEqual(s.unseenSeasonSteps, 1)
        s.markSeasonSeen()
        XCTAssertEqual(s.unseenSeasonSteps, 0)

        let honey = s.honey
        XCTAssertNil(s.claimSeasonStep(2, now: at(4, 20), calendar: cal))
        XCTAssertEqual(s.claimSeasonStep(1, now: at(4, 20), calendar: cal), .honey(22))
        XCTAssertEqual(s.honey, honey + 22)
        XCTAssertNil(s.claimSeasonStep(1, now: at(4, 20), calendar: cal), "a step pays once")
        p = s.seasonProgress(now: at(4, 20), calendar: cal)!
        XCTAssertEqual(p.claimable, [])
    }

    func testSteadyNightPaysOncePerDayAndOverLimitTasksPayNothing() {
        var s = hive(at(4, 9))
        let sleep = SleepSummary(source: .health, bedtime: at(3, 23), wake: at(4, 7), asleepSeconds: 8 * 3600)
        s.setVigor(from: sleep, now: at(4, 9, 30), calendar: cal)
        XCTAssertGreaterThanOrEqual(s.vigor?.level ?? .resting, .steady)
        XCTAssertEqual(s.season?.current?.petals, 2)
        s.setVigor(from: sleep, now: at(4, 9, 40), calendar: cal)
        XCTAssertEqual(s.season?.current?.petals, 2)

        for i in 0..<Balance.selfReportedFullPayPerDay { doTask(&s, at(4, 10 + i)) }
        let before = s.season!.current!.petals
        doTask(&s, at(4, 17))
        XCTAssertEqual(s.season?.current?.petals, before, "tasks past the daily limit earn no petals")
    }

    func testTrackHoldsKeepsakesAndRollsOverWithTheMonth() {
        var s = hive(at(4, 9))
        s.grantSeasonPetals(10 * 22, now: at(4, 9), calendar: cal)
        XCTAssertEqual(s.seasonProgress(now: at(4, 9), calendar: cal)?.steps, 22)
        XCTAssertEqual(s.claimSeasonStep(8, now: at(4, 9), calendar: cal), .decoration(slot: 1))
        XCTAssertEqual(s.claimSeasonStep(5, now: at(4, 9), calendar: cal), .jelly(1))
        XCTAssertEqual(s.royalJelly, 1)
        let first = SeasonBook.variant(season: "2027-01", plant: 1, slot: 1)
        let second = SeasonBook.variant(season: "2027-01", plant: 1, slot: 2)
        XCTAssertEqual(first, 2_027_011)
        XCTAssertEqual(SeasonBook.look(ofVariant: first)?.bloom.key, "snowdrop")
        XCTAssertEqual(SeasonBook.look(ofVariant: first)?.slot, 1)
        XCTAssertEqual(s.seasonDecorations, [first])

        // Only an earned flower can be set down.
        s.honey = 500
        let spot = s.suggestedSpot(for: .decoration)!
        XCTAssertEqual(s.place(.decoration, at: spot, variant: second, now: at(4, 9)), .doesNotFit)
        XCTAssertNil(s.place(.decoration, at: spot, variant: first, now: at(4, 9)))

        // February: what was reached but not claimed is handed over, and a new track opens.
        let jelly = s.royalJelly
        for day in 5...31 {
            s.advance(to: at(day, 9), calendar: cal)
            s.noteOpened(now: at(day, 9))
        }
        s.advance(to: at(1, 9, month: 2), calendar: cal)
        XCTAssertEqual(s.season?.current?.id, "2027-02")
        XCTAssertEqual(s.season?.current?.petals, 0)
        XCTAssertEqual(s.seasonProgress(now: at(1, 9, month: 2), calendar: cal)?.bloom.key, "crocus")
        XCTAssertEqual(s.season?.past, [SeasonRecord(id: "2027-01", plant: 1, steps: 22)])
        XCTAssertTrue(s.ownsDecoration(second))
        XCTAssertEqual(s.royalJelly, jelly + 1, "step 15's royal jelly")
        XCTAssertEqual(s.season?.emblems, [], "the emblem needs all 30 steps")
    }

    func testFullTrackEarnsTheEmblem() {
        var s = hive(at(4, 9))
        s.grantSeasonPetals(1000, now: at(4, 9), calendar: cal)
        let p = s.seasonProgress(now: at(4, 9), calendar: cal)!
        XCTAssertEqual(p.steps, 30)
        XCTAssertTrue(p.isComplete)
        XCTAssertEqual(s.claimSeasonStep(30, now: at(4, 9), calendar: cal), .emblem)
        XCTAssertEqual(s.season?.emblems, ["2027-01"])
        XCTAssertEqual(s.shownEmblem?.key, "snowdrop")
        s.setEmblem(nil)
        XCTAssertNil(s.shownEmblem)
        s.setEmblem("2026-07")
        XCTAssertNil(s.shownEmblem, "only an earned emblem can be shown")
    }

    func testOldSavesLoadWithoutSeasonOrWinter() throws {
        var s = hive(at(4, 9))
        doTask(&s, at(4, 10))
        var json = try JSONSerialization.jsonObject(with: JSONEncoder().encode(s)) as! [String: Any]
        XCTAssertNotNil(json["season"])
        XCTAssertNotNil(json["winter"])
        json["season"] = nil
        json["winter"] = nil
        let old = try JSONDecoder().decode(GameState.self, from: JSONSerialization.data(withJSONObject: json))
        XCTAssertNil(old.season)
        XCTAssertFalse(old.isWintering)
        // And a save with them comes back the same.
        XCTAssertEqual(try JSONDecoder().decode(GameState.self, from: JSONEncoder().encode(s)).season, s.season)
    }

    // MARK: Winter

    func testWinterFreezesTheHiveAndKeepsTheStreak() {
        var s = hive(at(4, 9))
        s.honey = 500
        let nursery = s.suggestedSpot(for: .broodNursery)!
        doTask(&s, at(4, 10))
        XCTAssertEqual(s.streak.count, 1)
        XCTAssertNil(s.place(.ripeningGallery, at: nursery, now: at(4, 10)))
        let build = s.builds.first!
        let trip = s.trips.first!
        let cohorts = s.cohorts(at: at(4, 10), calendar: cal)

        XCTAssertNil(s.startWinter(now: at(4, 10, 5), calendar: cal))
        XCTAssertTrue(s.isWintering)
        XCTAssertEqual(s.startWinter(now: at(4, 10, 6), calendar: cal), .alreadyOn)
        XCTAssertTrue(s.hasDiscovered("behavior-winter-cluster"))
        let frozen = s

        // Ten days pass. Nothing moves, nothing is charged, and no alert but the reminder.
        XCTAssertEqual(s.advance(to: at(14, 12), lockOnSince: at(4, 0), calendar: cal), [])
        var same = frozen
        same.clock = s.clock
        XCTAssertEqual(s, same)
        XCTAssertEqual(s.clock, frozen.clock)
        XCTAssertEqual(s.plannedAlerts(now: at(5, 12), calendar: cal).map(\.title), ["Winter ends tomorrow"])

        let wake = s.wakeFromWinter(now: at(14, 12), calendar: cal)!
        XCTAssertFalse(s.isWintering)
        XCTAssertEqual(wake.days, 10)
        XCTAssertTrue(wake.streakKept)
        XCTAssertEqual(wake.flow?.bonus, 0.5)
        XCTAssertEqual(s.streak.count, 1)
        XCTAssertEqual(s.honey, frozen.honey)
        XCTAssertEqual(s.builds.first?.remainingWork, build.remainingWork)
        // The trip comes home as long after waking as it had left to go.
        let frozenFor = at(14, 12).timeIntervalSince(at(4, 10, 5))
        XCTAssertEqual(s.trips.first?.returnsAt, trip.returnsAt.addingTimeInterval(frozenFor))
        // Nobody aged.
        XCTAssertEqual(s.beeAges(at: at(14, 12), calendar: cal).map(\.age), cohorts.map {
            GameState.days(from: $0.day, to: "2027-01-04", calendar: cal)
        })

        // The streak carries on: the wake day counts as the day after the day winter began.
        let events = s.advance(to: at(14, 13), calendar: cal)
        XCTAssertFalse(events.contains { if case .streakSaved = $0 { return true }; if case .streakLost = $0 { return true }; return false })
        XCTAssertEqual(s.honey, frozen.honey)
        XCTAssertEqual(s.waiting(.honey), frozen.waiting(.honey) + s.tally.honeyRipened - frozen.tally.honeyRipened, accuracy: 0.01)
        doTask(&s, at(15, 10))
        XCTAssertEqual(s.streak.count, 2)

        // After a winter the player chose, the next one waits a week.
        XCTAssertEqual(s.startWinter(now: at(15, 11), calendar: cal), .resting(until: at(21, 12)))
        for day in 16...21 {
            s.advance(to: at(day, 13), calendar: cal)
            s.noteOpened(now: at(day, 13))
        }
        XCTAssertNil(s.winterBlock(now: at(21, 13)))
    }

    func testWinterPastFourteenDaysEndsTheStreakButNothingElse() {
        var s = hive(at(4, 9))
        doTask(&s, at(4, 10))
        s.advance(to: at(4, 12), calendar: cal)
        let honey = s.honey
        s.startWinter(now: at(4, 12), calendar: cal)
        XCTAssertEqual(s.winterStreakSafeUntil, at(18, 12))
        let wake = s.wakeFromWinter(now: at(20, 9), calendar: cal)!
        XCTAssertFalse(wake.streakKept)
        XCTAssertEqual(wake.streakWas, 1)
        XCTAssertEqual(s.streak.count, 0)
        XCTAssertEqual(s.honey, honey)
        XCTAssertEqual(s.advance(to: at(20, 10), calendar: cal).filter { if case .streakLost = $0 { return true }; return false }, [])
        XCTAssertEqual(s.honey, honey + s.tally.honeyRipened, accuracy: 60)
    }

    func testUnopenedHiveClustersByItselfAfterThreeDays() {
        var s = hive(at(4, 9))
        s.honey = 400
        doTask(&s, at(4, 10))
        // Opened for the last time at 10:00 on the 4th. The notice is planned for the moment it clusters.
        XCTAssertTrue(s.plannedAlerts(now: at(4, 10), calendar: cal).contains { $0.title == "The bees have clustered" && $0.fireAt == at(7, 10) })

        // Back three weeks later.
        s.advance(to: at(25, 15), calendar: cal)
        XCTAssertTrue(s.isWintering)
        XCTAssertEqual(s.winterCluster, WinterCluster(since: at(7, 10), auto: true))
        XCTAssertEqual(s.clock, at(7, 10))
        // The two missed days before the cluster were covered by honey, as always. Nothing after.
        XCTAssertEqual(s.tally.reservesUsed, 100, accuracy: 30)
        XCTAssertEqual(s.streak.count, 1)
        let honey = s.honey

        // The first thing the player does wakes the hive. The streak's freeze ran out on the 21st.
        let result = doTask(&s, at(25, 16))
        XCTAssertFalse(s.isWintering)
        XCTAssertEqual(s.winter?.lastWake?.auto, true)
        XCTAssertEqual(s.winter?.lastWake?.streakKept, false)
        XCTAssertEqual(s.streak.count, 1, "the old streak ended and today starts a new one")
        XCTAssertEqual(s.honey, honey, accuracy: 0.01)
        XCTAssertNil(s.winter?.readyAt, "a cluster the hive made itself costs no waiting")
        // Welcome back: half as much again on every trip today.
        guard case .sent(let trip) = result else { return XCTFail("\(result)") }
        let base = Balance.nectar(for: .selfReported, plannedAhead: true) * (1 + s.foragerBonus(at: at(25, 16), calendar: cal))
        XCTAssertEqual(trip.nectar, (base * 1.5).rounded())
        XCTAssertEqual(s.winterWakeToShow?.days, 18)
        s.markWinterWakeSeen()
        XCTAssertNil(s.winterWakeToShow)
        // The next day the flow is over.
        XCTAssertEqual(s.flowBonus(at: at(26, 12), calendar: cal), 0)
    }

    func testOpeningEveryDayNeverClusters() {
        var s = hive(at(4, 9))
        for day in 5...12 {
            s.advance(to: at(day, 9), calendar: cal)
            s.noteOpened(now: at(day, 9))
            XCTAssertFalse(s.isWintering)
        }
    }

    func testShortAutoClusterKeepsTheStreak() {
        var s = hive(at(4, 9))
        s.honey = 400
        doTask(&s, at(4, 10))
        s.advance(to: at(12, 9), calendar: cal)
        XCTAssertTrue(s.isWintering)
        let wake = s.wakeFromWinter(now: at(12, 9), calendar: cal)!
        XCTAssertTrue(wake.streakKept)
        XCTAssertEqual(wake.days, 5)
        s.advance(to: at(12, 10), calendar: cal)
        doTask(&s, at(12, 11))
        XCTAssertEqual(s.streak.count, 2)
    }

    func testRaidWaitsForTheHiveToWake() {
        var s = hive(at(4, 9))
        s.createdAt = at(4, 9).addingTimeInterval(-10 * 86400)
        // Wednesday morning: wasps sighted for Saturday 5 pm.
        s.advance(to: at(6, 10), calendar: cal)
        s.noteOpened(now: at(6, 10))
        XCTAssertEqual(s.raidComing?.landsAt, at(9, 17))
        s.startWinter(now: at(6, 11), calendar: cal)
        s.advance(to: at(10, 9), calendar: cal)
        XCTAssertNotNil(s.raidComing, "no raid lands on a sleeping hive")
        XCTAssertNil(s.week?.lastRaid)
        // Sunday morning, same week: they come tomorrow instead.
        s.wakeFromWinter(now: at(10, 9), calendar: cal)
        XCTAssertEqual(s.raidComing?.landsAt, at(11, 9))
    }

    func testSundayIsANectarFlow() {
        var s = hive(at(4, 9))
        XCTAssertEqual(s.flowBonus(at: at(9, 12), calendar: cal), 0)
        XCTAssertEqual(s.flowBonus(at: at(10, 12), calendar: cal), 1)
        // Sunday runs to 4 am on Monday, like every game day.
        XCTAssertEqual(s.flowBonus(at: at(11, 3), calendar: cal), 1)
        XCTAssertEqual(s.nectarFlow(at: at(10, 12), calendar: cal)?.until, at(11, 4))
        XCTAssertEqual(s.flowBonus(at: at(11, 5), calendar: cal), 0)
        guard case .sent(let sunday) = doTask(&s, at(10, 12)) else { return XCTFail() }
        let base = Balance.nectar(for: .selfReported, plannedAhead: true) * (1 + s.foragerBonus(at: at(10, 12), calendar: cal))
        XCTAssertEqual(sunday.nectar, (base * 2).rounded())
    }
}

private extension GameState.TickResult {
    var isSent: Bool { if case .sent = self { return true }; return false }
}
