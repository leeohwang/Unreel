import UIKit

/// The game is played in landscape; Instagram, which opens over it, stays upright.
/// The app delegate asks here which way the screen may turn.
@MainActor
enum Orientation {
    private(set) static var allowed: UIInterfaceOrientationMask = .landscape

    /// Turns the screen for the game (landscape) or for Instagram (portrait).
    static func set(forInstagram: Bool) {
        let mask: UIInterfaceOrientationMask = forInstagram ? .portrait : .landscape
        guard mask != allowed else { return }
        allowed = mask
        apply()
    }

    /// Asks every window to follow `allowed`. Safe to call again, e.g. when the app comes to the front.
    static func apply() {
        for case let scene as UIWindowScene in UIApplication.shared.connectedScenes {
            for window in scene.windows {
                window.rootViewController?.setNeedsUpdateOfSupportedInterfaceOrientations()
            }
            scene.requestGeometryUpdate(.iOS(interfaceOrientations: allowed)) { _ in }
        }
    }
}
