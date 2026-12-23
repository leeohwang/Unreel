import Foundation

/// The words the Today screen uses for waits, results and confirmations.
enum TaskText {
    /// Minutes left, rounded up, and never less than one.
    static func minutes(until date: Date, now: Date) -> Int {
        max(1, Int((date.timeIntervalSince(now) / 60).rounded(.up)))
    }

    /// A live wait such as "Ready in 12 min", switching to seconds for the last minute.
    static func ready(at date: Date, now: Date) -> String {
        let seconds = max(1, Int(date.timeIntervalSince(now).rounded(.up)))
        if seconds < 60 { return String(localized: "Ready in \(seconds) sec") }
        return String(localized: "Ready in \(minutes(until: date, now: now)) min")
    }

    /// A clock such as "12:05" for foragers on their way home.
    static func clock(until date: Date, now: Date) -> String {
        let seconds = max(0, Int(date.timeIntervalSince(now).rounded(.up)))
        return String(format: "%d:%02d", seconds / 60, seconds % 60)
    }

    /// The wait on a task's check button, such as "12m", or nil when it isn't a matter of minutes.
    static func wait(_ block: GameState.TickResult, now: Date) -> String? {
        switch block {
        case .tooNew(let until), .tooSoon(let until): return GameTime.short(max(1, until.timeIntervalSince(now)))
        case .sent, .alreadyDone, .notToday, .needsMeasurement, .needsProof, .hiveAsleep: return nil
        }
    }

    /// Why a task can't be ticked, in two words, shown after tapping its check button.
    static func reason(_ result: GameState.TickResult) -> String? {
        switch result {
        case .sent: return nil
        case .alreadyDone: return String(localized: "Already done")
        case .notToday: return String(localized: "Another day")
        case .needsMeasurement: return String(localized: "Measured")
        case .needsProof: return String(localized: "Needs proof")
        case .hiveAsleep: return String(localized: "Hive asleep")
        case .tooNew: return String(localized: "New task")
        case .tooSoon: return String(localized: "Next trip")
        }
    }

    /// What VoiceOver says about a task that can't be ticked yet.
    static func status(_ block: GameState.TickResult, now: Date) -> String? {
        switch block {
        case .tooNew(let until), .tooSoon(let until): return ready(at: until, now: now)
        case .hiveAsleep: return String(localized: "Counts again in the morning")
        case .needsMeasurement: return String(localized: "Your phone confirms this one")
        case .needsProof: return nil
        case .notToday: return String(localized: "Planned for another day")
        case .alreadyDone, .sent: return nil
        }
    }

    /// The full explanation VoiceOver reads after tapping a task's check button.
    static func explanation(_ result: GameState.TickResult, now: Date) -> String {
        switch result {
        case .sent(let trip):
            return String(localized: "\(trip.scout) and the foragers are out. Back in about \(minutes(until: trip.returnsAt, now: now)) min with \(Int(trip.nectar)) nectar.")
        case .alreadyDone:
            return String(localized: "This one is already done. Nice work.")
        case .notToday:
            return String(localized: "This task belongs to another day.")
        case .needsMeasurement:
            return String(localized: "Your phone confirms this one, so there is nothing to tick.")
        case .needsProof:
            return String(localized: "This one is finished with its focus timer or photo.")
        case .hiveAsleep:
            return String(localized: "The hive is asleep. Ticks count again in the morning.")
        case .tooNew(let until):
            return String(localized: "This task is brand new. You can tick it 15 minutes after writing it. \(ready(at: until, now: now)).")
        case .tooSoon(let until):
            return String(localized: "The foragers have only just left. They need 30 minutes between trips. \(ready(at: until, now: now)).")
        }
    }

    /// How the phone confirms a measured task (a VoiceOver hint).
    static func howConfirmed(_ measure: Measure, targets: SleepTargets) -> String {
        switch measure {
        case .sleepGoal:
            return String(localized: "Apple Health shows that your sleep met your goal.")
        case .bedtimeKept:
            return String(localized: "You put the hive to bed on time in the evening journal.")
        case .lockOn:
            return String(localized: "The Instagram lock stays on all day.")
        case .steps:
            return String(localized: "Apple Health counts \(targets.stepGoal) steps, your daily goal.")
        case .workout:
            return String(localized: "A workout is recorded in Apple Health.")
        }
    }

    static func symbol(_ measure: Measure) -> String {
        switch measure {
        case .sleepGoal: return "bed.double.fill"
        case .bedtimeKept: return "moon.stars.fill"
        case .lockOn: return "lock.fill"
        case .steps: return "figure.walk"
        case .workout: return "figure.run"
        }
    }
}
