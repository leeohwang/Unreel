import Foundation

/// The swarm's actions: raising the queen, steering the scouts, and leaving.
extension GameStore {
    @discardableResult
    func raiseQueen() -> GameState.SwarmBlock? { act { $0.raiseQueen(now: $1) } }

    @discardableResult
    func favor(_ site: HomeSite) -> GameState.SwarmBlock? { act { $0.favor(site, now: $1) } }

    /// The swarm leaves for its new home. The comb starts again; the player's own things stay.
    @discardableResult
    func liftOff(newName: String) -> GameState.SwarmBlock? {
        let block = act { $0.liftOff(newName: newName, now: $1) }
        if block == nil { clearEvents() }
        return block
    }

    func markArrivalSeen() { act { s, _ in s.markArrivalSeen() } }

    #if DEBUG
    /// Debug builds only: a full hive with royal jelly for the queen.
    func debugSwarmFever() { act { $0.debugSwarmFever(now: $1) } }
    /// Debug builds only: the favourite site reaches its quorum.
    func debugSwarmQuorum() { act { $0.debugSwarmQuorum(now: $1) } }
    #endif
}
