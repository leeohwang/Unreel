import Foundation

/// What the season and winter screens ask of the game.
extension GameStore {
    // MARK: Bloom season

    var seasonProgress: SeasonProgress? { state.seasonProgress(now: Date()) }

    /// Takes the reward of a reached step. Nil when there is nothing to take.
    @discardableResult
    func claimSeasonStep(_ step: Int) -> SeasonReward? { act { $0.claimSeasonStep(step, now: $1) } }

    /// The player has seen the steps reached so far.
    func markSeasonSeen() {
        guard state.unseenSeasonSteps > 0 else { return }
        act { s, _ in s.markSeasonSeen() }
    }

    /// Shows an earned emblem by the hive's name, or none.
    func setEmblem(_ season: String?) { act { s, _ in s.setEmblem(season) } }

    /// South of the equator the same plants flower six months later.
    func noteHemisphere() {
        let southern = GameStore.southernRegions.contains(Locale.current.region?.identifier ?? "")
        guard (state.season?.southern ?? false) != southern else { return }
        act { s, _ in s.setSouthern(southern) }
    }

    private static let southernRegions: Set<String> = [
        "AU", "NZ", "ZA", "AR", "CL", "UY", "PY", "BO", "PE", "BR", "NA", "BW", "ZW", "MZ", "MG", "LS", "SZ", "FJ", "PG",
    ]

    // MARK: Winter and nectar flows

    /// The nectar flow running right now, if any.
    var nectarFlow: NectarFlow? { state.nectarFlow(at: Date()) }

    var winterBlock: GameState.WinterBlock? { state.winterBlock(now: Date()) }

    /// Puts the hive into its winter cluster. Nil means it worked.
    @discardableResult
    func startWinter() -> GameState.WinterBlock? { act { $0.startWinter(now: $1) } }

    /// Wakes a wintering hive, then runs the morning the hive was waiting for.
    func wakeFromWinter() async {
        guard state.isWintering else { return }
        act { s, now in _ = s.wakeFromWinter(now: now) }
        await appBecameActive()
    }

    func markWinterWakeSeen() {
        guard state.winterWakeToShow != nil else { return }
        act { s, _ in s.markWinterWakeSeen() }
    }

    #if DEBUG
    /// Debug builds only: as if nobody had opened the game for this many days.
    func debugAway(days: Double) {
        debugRewind(seconds: days * 86400)
    }

    /// Debug builds only: petals as if earned by play.
    func debugPetals(_ count: Int) { act { $0.grantSeasonPetals(count, now: $1) } }
    #endif
}
