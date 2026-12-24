import Foundation

/// A short message about something that happened in the hive.
struct HiveToast: Identifiable, Equatable {
    let id = UUID()
    let symbol: String
    /// A few words at most, or only a number when the symbol says what of.
    let text: String
    /// What VoiceOver should say instead, where `text` needs its symbol to be understood.
    var spoken: String? = nil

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
                    ? String(localized: "\(kind.name) built")
                    : String(localized: "\(kind.name) level \(level)")))
            case .foragersReturned(let scout, let amount):
                teams += 1
                nectar += amount
                lastScout = scout
            case .beesHatched(let count):
                bees += count
            case .streakSaved(let honey):
                reserves += honey
            case .streakLost(let was):
                toasts.append(HiveToast(symbol: "flame", text: String(localized: "\(was)-day streak ended")))
            case .cleared(let amount):
                cleared += 1
                pollen += amount
            case .milestone(let days):
                toasts.append(HiveToast(symbol: "crown.fill", text: String(localized: "\(days)-day streak")))
            }
        }

        if teams > 0 {
            toasts.append(HiveToast(symbol: "drop.fill", text: "+\(HiveFormat.whole(nectar))", spoken: teams == 1
                ? String(localized: "\(lastScout) and the foragers returned with \(HiveFormat.whole(nectar)) nectar.")
                : String(localized: "\(teams) forager teams returned with \(HiveFormat.whole(nectar)) nectar.")))
        }
        if bees > 0 {
            toasts.append(HiveToast(symbol: "sparkles", text: String(localized: "+\(bees) hatched"), spoken: bees == 1
                ? String(localized: "A new bee hatched.")
                : String(localized: "\(bees) new bees hatched.")))
        }
        if cleared > 0 {
            if pollen >= 1 {
                toasts.append(HiveToast(symbol: "circle.grid.cross.fill", text: "+\(HiveFormat.whole(pollen))",
                                        spoken: String(localized: "The ground is clear. You got \(HiveFormat.whole(pollen)) pollen.")))
            } else {
                toasts.append(HiveToast(symbol: "sparkles", text: String(localized: "Cleared")))
            }
        }
        if reserves > 0 {
            toasts.append(HiveToast(symbol: "flame.fill", text: String(localized: "Streak saved"),
                                    spoken: String(localized: "Your honey reserves protected your streak. It cost \(HiveFormat.whole(reserves)) honey.")))
        }
        return toasts
    }
}
