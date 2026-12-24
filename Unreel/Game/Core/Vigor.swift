import Foundation

/// Turns one night's sleep into a 0...100 score and a vigor level.
/// Everything is compared with the user's own targets and baseline, never with other people.
enum VigorScore {
    static func score(_ sleep: SleepSummary, targets: SleepTargets, calendar: Calendar = .current) -> Int {
        // Duration against the user's own goal: full marks at the goal, none at 60% of it.
        let ratio = sleep.asleepSeconds / max(1, targets.goalHours * 3600)
        let duration = clamp((ratio - 0.6) / 0.4)

        // Consistency: how close bedtime and wake time were to the targets (none at 90 minutes off).
        let bedOff = minutesOff(sleep.bedtime, target: targets.bedtimeMinutes, calendar: calendar)
        let wakeOff = minutesOff(sleep.wake, target: targets.wakeMinutes, calendar: calendar)
        let consistency = (clamp(1 - bedOff / 90) + clamp(1 - wakeOff / 90)) / 2

        // Body signals against the 14-day baseline, when the tracker provides them.
        var body: [Double] = []
        if let hrv = sleep.hrv, let base = sleep.hrvBaseline, base > 0 {
            body.append(clamp((hrv / base - 0.8) / 0.2))
        }
        if let hr = sleep.restingHR, let base = sleep.restingHRBaseline, base > 0 {
            body.append(clamp((1.1 - hr / base) / 0.1))
        }

        var points = duration * 50 + consistency * 30
        var outOf = 80.0
        if !body.isEmpty {
            points += body.reduce(0, +) / Double(body.count) * 20
            outOf = 100
        }
        return Int((points / outOf * 100).rounded())
    }

    static func level(score: Int, source: SleepSummary.Source) -> VigorLevel {
        // Without a tracker the hive can reach Steady but not higher.
        if source == .manual { return score >= 55 ? .steady : .resting }
        if score >= 80 { return .thriving }
        if score >= 55 { return .steady }
        return .resting
    }

    private static func clamp(_ x: Double) -> Double { min(1, max(0, x)) }

    /// Minutes between a moment's clock time and a target clock time, around midnight if shorter.
    private static func minutesOff(_ date: Date, target: Int, calendar: Calendar) -> Double {
        let c = calendar.dateComponents([.hour, .minute], from: date)
        let m = (c.hour ?? 0) * 60 + (c.minute ?? 0)
        let d = abs(m - target)
        return Double(min(d, 1440 - d))
    }
}
