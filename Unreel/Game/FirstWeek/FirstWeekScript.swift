import Foundation

/// Every word of the first week. Change the wording here; nothing else depends on it.
enum FirstWeekScript {
    /// What Hunee (and once, Buzzkill) says when a day opens.
    static func lines(for day: FirstWeekDay, state: GameState) -> [IntroLine] {
        let scout = state.firstWeekScout
        switch day {
        case .building:
            return [IntroLine(.huneeCalm, "Day one: you built us a home, and nobody forgets that!")]
        case .dance:
            return [
                IntroLine(.huneeCalm, "Morning! I sent \(scout.name) out early, and here she comes."),
                IntroLine(.huneeCalm, "A scout dances to show where the flowers are."),
                IntroLine(.huneeCalm, "Read her dance right and she brings extra nectar!"),
            ]
        case .receivers:
            return [
                IntroLine(.huneeCalm, "See the bees at the gallery? Those are our receivers."),
                IntroLine(.huneeCalm, "They take nectar from the foragers and fan it into honey."),
                IntroLine(.huneeCalm, "Every bee changes jobs as she grows up, so come meet them!"),
            ]
        case .scout:
            return [
                IntroLine(.huneeCalm, "Time you met \(scout.name) properly: \(traitLine(scout))"),
                IntroLine(.huneeCalm, "She's flying home from flowers nobody here has seen!"),
            ]
        case .raidWarning:
            return [
                IntroLine(.buzzkillTaunt, "Miss me? I'm coming back, and this time I'm hungry."),
                IntroLine(.huneeAlarmed, waspLine(state)),
                IntroLine(.huneeCalm, "Guard Posts near our stores turn them away, so keep them close."),
            ]
        case .weeklyGoal:
            return [
                IntroLine(.huneeCalm, "You've kept us busy all week, so let's aim at something!"),
                IntroLine(.huneeCalm, "Pick a goal, reach it, and the Queen pays in royal jelly."),
            ]
        case .season:
            return [
                IntroLine(.huneeCalm, "A whole week together, and the hive has never looked better!"),
                IntroLine(.huneeCalm, "Out there the season is in bloom, and every good day moves us along."),
                IntroLine(.huneeCalm, "The Queen sends royal jelly with her thanks. The hive is all yours now!"),
            ]
        }
    }

    /// When the wasps land, as it stands when the bubble is read.
    private static func waspLine(_ state: GameState) -> String {
        guard let lands = state.raidComing?.landsAt else { return "Wasps were sighted near the hive! They'll be back every week." }
        let days = GameState.days(from: GameState.day(of: Date()), to: GameState.day(of: lands))
        switch days {
        case ...0: return "Wasps sighted! They land today."
        case 1: return "Wasps sighted! They land tomorrow."
        default: return "Wasps sighted! They land in \(days) days."
        }
    }

    /// "up before the dew dries, and mad about clover."
    private static func traitLine(_ scout: ScoutProfile) -> String {
        let trait = scout.trait.prefix(1).lowercased() + scout.trait.dropFirst()
        let flower = scout.favorite.name.lowercased()
        return trait.isEmpty ? "she is mad about \(flower)." : "\(trait), and mad about \(flower)."
    }

    /// The card's name for each day, and its picture (an SF Symbol).
    static func title(_ day: FirstWeekDay) -> String {
        switch day {
        case .building: return "Build"
        case .dance: return "Dance"
        case .receivers: return "Colony"
        case .scout: return "Scout"
        case .raidWarning: return "Wasps"
        case .weeklyGoal: return "Goal"
        case .season: return "Season"
        }
    }

    static func symbol(_ day: FirstWeekDay) -> String {
        switch day {
        case .building: return "hammer.fill"
        case .dance: return "map.fill"
        case .receivers: return "person.3.fill"
        case .scout: return "binoculars.fill"
        case .raidWarning: return "exclamationmark.shield.fill"
        case .weeklyGoal: return "target"
        case .season: return "leaf.fill"
        }
    }

    static let cardTitle = "First week"
}
