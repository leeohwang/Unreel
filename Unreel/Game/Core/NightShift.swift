import Foundation

/// What the builders got done in one night shift, for the hive screen and the morning report.
struct NightSummary: Codable, Equatable {
    var start: Date
    var end: Date
    /// Builders on the shift when it started.
    var builders: Int
    /// Seconds of building done during the shift, over all projects.
    var work: TimeInterval = 0
    /// The part of `work` that only happened because the shift doubles the pace.
    var extra: TimeInterval = 0
    var finished: [StructureKind] = []
}

/// What changed among the bees since the last morning report.
struct ColonyNews: Codable, Equatable {
    struct Change: Codable, Equatable {
        var role: BeeRole
        var count: Int
    }
    /// Bees that started a new job this morning.
    var grewUp: [Change] = []
    /// Bees that left of old age.
    var retired = 0
    var night: NightSummary?

    var isEmpty: Bool { grewUp.isEmpty && retired == 0 && night == nil }
}

extension GameState {
    /// Adds a stretch of building to the running night shift's summary. Called by `advance(to:)`
    /// for every stretch of time, before the builders' work is counted.
    mutating func noteNightWork(dt: TimeInterval, speed: Double) {
        guard let shift = nightShift, clock >= shift.start, clock < shift.end else { return }
        var night = lastNight?.start == shift.start ? lastNight! : NightSummary(start: shift.start, end: shift.end, builders: roster(at: shift.start).count(.builder))
        let projects = Double(builds.count + (clears ?? []).count)
        let work = dt * speed * projects
        night.work += work
        night.extra += work * (1 - 1 / Balance.nightShiftMultiplier)
        night.end = shift.end
        lastNight = night
    }

    /// Records the builds that finished in the stretch just counted, if a night shift was on.
    mutating func noteNightFinished(since countBefore: Int) {
        guard let shift = nightShift, var night = lastNight, night.start == shift.start,
              clock >= shift.start, clock < shift.end, tally.buildsFinished.count > countBefore else { return }
        night.finished += tally.buildsFinished[countBefore...]
        lastNight = night
    }

    /// The night shift that is on right now, with what it has done so far.
    func nightNow(at date: Date? = nil) -> NightSummary? {
        guard let shift = nightShift, nightShiftActive(at: date ?? clock) else { return nil }
        if let night = lastNight, night.start == shift.start { return night }
        return NightSummary(start: shift.start, end: shift.end, builders: roster(at: shift.start).count(.builder))
    }

    /// Gathers the colony's news for the morning report and starts counting afresh.
    mutating func takeColonyNews(now: Date, nightShiftKept: Bool, calendar: Calendar = .current) -> ColonyNews {
        var news = ColonyNews()
        news.grewUp = graduations(on: now, calendar: calendar).map { ColonyNews.Change(role: $0.role, count: $0.count) }
        news.retired = retiredSinceReport ?? 0
        retiredSinceReport = nil
        if nightShiftKept, var night = lastNight {
            night.end = min(night.end, now)
            news.night = night
        }
        return news
    }
}
