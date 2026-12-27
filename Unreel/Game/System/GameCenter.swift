import GameKit
import UIKit

/// Friend leaderboards, run by Apple's Game Center: the longest streak and the wasp raids
/// driven off. Nothing else is sent, and nothing at all before the player has tapped the
/// trophy once: until then the app never asks anyone to sign in.
///
/// The leaderboards have to exist in App Store Connect with the ids below.
@MainActor
final class GameCenter {
    static let shared = GameCenter()

    private enum Board {
        static let streak = "nectar.streak"
        static let raids = "nectar.raids"
    }

    /// The player has opened the leaderboards before, so signing in again at launch is expected.
    private static let joinedKey = "nectar.gameCenterJoined"
    private var hasJoined: Bool { UserDefaults.standard.bool(forKey: GameCenter.joinedKey) }

    private var hasAsked = false
    /// The player tapped the trophy and is waiting for the leaderboards.
    private var opensWhenReady = false
    /// What Game Center has from this run of the app.
    private var sent: [String: Int] = [:]

    private init() {}

    /// Signs a player who joined before back in, without showing anything.
    func resume() {
        if hasJoined { signIn() }
    }

    /// The trophy: opens the leaderboards, signing in first when needed.
    func open() {
        if GKLocalPlayer.local.isAuthenticated {
            show()
        } else if hasAsked {
            // Game Center asks only once per run of the app.
            HiveGuide.shared.notice = String(localized: "Sign in to Game Center in Settings")
        } else {
            opensWhenReady = true
            signIn()
        }
    }

    /// Sends the scores that have grown. Cheap to call often.
    func report(_ state: GameState) {
        guard GKLocalPlayer.local.isAuthenticated, hasJoined else { return }
        submit(state.streak.best, to: Board.streak)
        submit(state.week?.raidsDrivenOff ?? 0, to: Board.raids)
    }

    private func submit(_ score: Int, to board: String) {
        guard score > 0, score > sent[board, default: 0] else { return }
        sent[board] = score
        Task {
            do {
                try await GKLeaderboard.submitScore(score, context: 0, player: GKLocalPlayer.local, leaderboardIDs: [board])
            } catch {
                // Offline, or no such leaderboard yet: the next run of the app tries again.
            }
        }
    }

    private func signIn() {
        guard !hasAsked else { return }
        hasAsked = true
        GKLocalPlayer.local.authenticateHandler = { [weak self] screen, _ in
            Task { @MainActor in self?.answered(with: screen) }
        }
    }

    private func answered(with screen: UIViewController?) {
        if let screen {
            // Only for a player who asked: someone signed out since last time is left alone.
            if opensWhenReady { GameCenter.top?.present(screen, animated: true) }
        } else if GKLocalPlayer.local.isAuthenticated {
            if opensWhenReady {
                opensWhenReady = false
                UserDefaults.standard.set(true, forKey: GameCenter.joinedKey)
                show()
            }
            report(GameStore.shared.state)
        } else if opensWhenReady {
            opensWhenReady = false
            HiveGuide.shared.notice = String(localized: "Sign in to Game Center in Settings")
        }
    }

    private func show() {
        UserDefaults.standard.set(true, forKey: GameCenter.joinedKey)
        report(GameStore.shared.state)
        GKAccessPoint.shared.trigger(state: .leaderboards) {}
    }

    /// The screen in front, to show Game Center's sign-in on.
    private static var top: UIViewController? {
        let windows = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.flatMap(\.windows)
        var screen = windows.first(where: \.isKeyWindow)?.rootViewController
        while let next = screen?.presentedViewController { screen = next }
        return screen
    }
}
