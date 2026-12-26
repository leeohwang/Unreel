import Foundation

/// A local notification the app should have scheduled. Worked out from the
/// game state alone, so the app can replace all of them whenever the state changes.
struct PlannedAlert: Equatable {
    var id: String
    var fireAt: Date
    var title: String
    var body: String
}

extension GameState {
    /// At most three a day, each about something the user's own action caused
    /// or something ready for them, and none while the hive is asleep.
    func plannedAlerts(now: Date, calendar: Calendar = .current) -> [PlannedAlert] {
        // A wintering hive is quiet.
        if isWintering { return winterAlerts(now: now, calendar: calendar) }
        var all: [PlannedAlert] = []
        if let cluster = clusterAlert(now: now, calendar: calendar) { all.append(cluster) }
        for build in builds {
            all.append(PlannedAlert(id: "build-\(build.id.uuidString)", fireAt: projectedFinish(of: build, calendar: calendar),
                                    title: "\(build.kind.name) is ready",
                                    body: "Your builders finished level \(build.toLevel) and are free for the next job."))
        }
        for trip in trips {
            // With a patch to dance for, the alert says where she found it.
            let patch = trip.patchID.flatMap { meadow?.patch($0) }
            all.append(PlannedAlert(id: "trip-\(trip.id.uuidString)", fireAt: trip.returnsAt,
                                    title: patch.map { "\(trip.scout) found \($0.flower.name.lowercased()) to the \($0.direction)" }
                                        ?? "\(trip.scout) found nectar",
                                    body: patch == nil
                                        ? "Foragers are back from \"\(trip.taskTitle)\" with \(Int(trip.nectar)) nectar."
                                        : "She is dancing. Read her dance for \(Int((Balance.danceBonusShare * 100).rounded()))% more nectar."))
        }
        // Foragers about to come home to full cells.
        if let tremble = trembleStart(after: now, calendar: calendar) {
            all.append(PlannedAlert(id: "tremble-\(GameState.day(of: tremble.at, calendar: calendar))", fireAt: tremble.at,
                                    title: "Foragers are waiting",
                                    body: Self.trembleBody(tremble.cause)))
        }
        // The morning report, at the target wake time.
        let wake = GameState.next(minutes: targets.wakeMinutes, after: now, calendar: calendar)
        let news = firstWeekMorning(wake: wake, calendar: calendar)
        all.append(PlannedAlert(id: "morning-\(GameState.day(of: wake, calendar: calendar))", fireAt: wake,
                                title: news?.title ?? "The hive is waking up",
                                body: news?.body ?? "See how last night's sleep set today's vigor."))

        all += weekAlerts(now: now, calendar: calendar)

        var perDay: [String: Int] = [:]
        var kept: [PlannedAlert] = []
        for alert in all.sorted(by: { $0.fireAt < $1.fireAt }) where alert.fireAt > now {
            let isMorning = alert.id.hasPrefix("morning-")
            if !isMorning, quiet(at: alert.fireAt, calendar: calendar) { continue }
            let day = GameState.day(of: alert.fireAt, calendar: calendar)
            guard perDay[day, default: 0] < 3 else { continue }
            perDay[day, default: 0] += 1
            kept.append(alert)
        }
        return kept
    }

    /// Between the target bedtime and the target wake time.
    private func quiet(at date: Date, calendar: Calendar) -> Bool {
        let c = calendar.dateComponents([.hour, .minute], from: date)
        let m = (c.hour ?? 0) * 60 + (c.minute ?? 0)
        let bed = targets.bedtimeMinutes, wake = targets.wakeMinutes
        return bed > wake ? (m >= bed || m < wake) : (m >= bed && m < wake)
    }

    static func trembleBody(_ cause: TrembleCause) -> String {
        switch cause {
        case .honeyFull: return "The honey stores are full, so they can't unload. Spend honey or add room."
        case .honeyWaiting: return "The nectar cells are full of ripe honey. Collect it to make room."
        case .cellsFull: return "The nectar cells are full, so they can't unload. More cells or a bigger Ripening Gallery will help."
        }
    }
}
