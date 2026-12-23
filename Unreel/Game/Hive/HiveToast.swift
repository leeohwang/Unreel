import Foundation

/// A short message about something that happened in the hive.
struct HiveToast: Identifiable, Equatable {
    let id = UUID()
    let symbol: String
    let text: String

    /// One toast per thing worth saying. After a long absence, returning foragers,
    /// new bees and honey spent on the streak are each added up into one toast.
    static func make(from events: [GameEvent]) -> [HiveToast] {
        var toasts: [HiveToast] = []
        var teams = 0, bees = 0
        var nectar = 0.0, reserves = 0.0, pollen = 0.0
        var cleared = 0
        var lastScout = ""

        for event in events {
            switch event {
            case .buildFinished(let kind, let level):
                toasts.append(HiveToast(symbol: "hammer.fill", text: level == 1
                    ? String(localized: "\(kind.name) is built.")
                    : String(localized: "\(kind.name) reached level \(level).")))
            case .foragersReturned(let scout, let amount):
                teams += 1
                nectar += amount
                lastScout = scout
            case .beesHatched(let count):
                bees += count
            case .streakSaved(let honey):
                reserves += honey
            case .streakLost(let was):
                toasts.append(HiveToast(symbol: "flame", text: String(localized: "Your streak of \(was) days has ended. A new one starts with your next task.")))
            case .cleared(let amount):
                cleared += 1
                pollen += amount
            case .milestone(let days):
                toasts.append(HiveToast(symbol: "crown.fill", text: String(localized: "You reached a streak of \(days) days.")))
            }
        }

        if teams == 1 {
            toasts.append(HiveToast(symbol: "drop.fill", text: String(localized: "\(lastScout) and the foragers returned with \(HiveFormat.whole(nectar)) nectar.")))
        } else if teams > 1 {
            toasts.append(HiveToast(symbol: "drop.fill", text: String(localized: "\(teams) forager teams returned with \(HiveFormat.whole(nectar)) nectar.")))
        }
        if bees == 1 {
            toasts.append(HiveToast(symbol: "sparkles", text: String(localized: "A new bee hatched.")))
        } else if bees > 1 {
            toasts.append(HiveToast(symbol: "sparkles", text: String(localized: "\(bees) new bees hatched.")))
        }
        if cleared > 0 {
            toasts.append(HiveToast(symbol: "sparkles", text: pollen >= 1
                ? String(localized: "The ground is clear. You got \(HiveFormat.whole(pollen)) pollen.")
                : String(localized: "The ground is clear.")))
        }
        if reserves > 0 {
            toasts.append(HiveToast(symbol: "flame.fill", text: String(localized: "Your honey reserves protected your streak. It cost \(HiveFormat.whole(reserves)) honey.")))
        }
        return toasts
    }
}
