import SwiftUI
import UIKit

/// A see-through window for the intro's arrows and short lines. The hive's build list
/// and chamber sheets cover everything in the app's own window, and an arrow has to
/// show on top of them. Touches go straight through this window.
@MainActor
final class IntroWindow {
    private var window: UIWindow?
    private var tapWatcher: TapWatcher?

    func show() {
        guard window == nil else { return }
        let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
        guard let scene = scenes.first(where: { $0.activationState == .foregroundActive }) ?? scenes.first else { return }
        let new = UIWindow(windowScene: scene)
        new.windowLevel = UIWindow.Level(rawValue: UIWindow.Level.normal.rawValue + 1)
        new.isUserInteractionEnabled = false
        new.backgroundColor = .clear
        // The director says everything here aloud instead.
        new.accessibilityElementsHidden = true
        let host = UIHostingController(rootView: IntroPointerLayer())
        host.view.backgroundColor = .clear
        new.rootViewController = host
        // Not made key: typing and touches stay with the app's window.
        new.isHidden = false
        window = new
    }

    func hide() {
        window?.isHidden = true
        window = nil
        tapWatcher?.stop()
        tapWatcher = nil
    }

    /// Calls `body` at the next tap anywhere in the app, without taking the tap away.
    func watchForTap(_ body: @escaping () -> Void) {
        let windows = window?.windowScene?.windows ?? []
        guard let main = windows.first(where: { $0 !== window && !$0.isHidden && $0.windowLevel == .normal }) else { return }
        tapWatcher?.stop()
        tapWatcher = TapWatcher(in: main, body)
    }
}

@MainActor
private final class TapWatcher: NSObject, UIGestureRecognizerDelegate {
    private let body: () -> Void
    private weak var view: UIView?
    private var recognizer: UITapGestureRecognizer?

    init(in view: UIView, _ body: @escaping () -> Void) {
        self.body = body
        self.view = view
        super.init()
        let tap = UITapGestureRecognizer(target: self, action: #selector(tapped))
        tap.cancelsTouchesInView = false
        tap.delegate = self
        view.addGestureRecognizer(tap)
        recognizer = tap
    }

    func stop() {
        if let recognizer { view?.removeGestureRecognizer(recognizer) }
        recognizer = nil
    }

    @objc private func tapped() { body() }

    func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer,
                           shouldRecognizeSimultaneouslyWith other: UIGestureRecognizer) -> Bool { true }
}
