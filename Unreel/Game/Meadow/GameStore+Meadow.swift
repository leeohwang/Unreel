import Foundation

/// What the meadow and dance screens ask of the game.
extension GameStore {
    /// The dances still going on, oldest first.
    var openDances: [Dance] { state.openDances(now: Date()) }

    /// The player taps a patch for a dance.
    @discardableResult
    func readDance(_ dance: Dance, pick: UUID) -> GameState.DanceRead {
        act { $0.readDance(dance.id, pick: pick, now: $1) }
    }

    /// Lets a dance go unread.
    func endDance(_ dance: Dance) { act { s, _ in s.endDance(dance.id) } }
}
