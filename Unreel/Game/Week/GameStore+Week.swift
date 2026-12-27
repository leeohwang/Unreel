import Foundation

/// The week's actions: the weekly goal and the wasp raid.
extension GameStore {
    @discardableResult
    func pickGoal(_ size: GoalSize) -> Bool { act { $0.pickGoal(size, now: $1) } }

    func markGoalSeen() { act { s, _ in s.markGoalSeen() } }

    func markRaidSeen() { act { s, _ in s.markRaidSeen() } }

    #if DEBUG
    /// Debug builds only: wasps that land in a few seconds.
    func debugRaid(inSeconds: TimeInterval = 8) { act { $0.debugRaid(now: $1, inSeconds: inSeconds) } }
    #endif
}
