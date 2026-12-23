import FamilyControls
import Foundation
import ManagedSettings
import UserNotifications

/// Holds the user's chosen apps shut for the length of a focus timer.
///
/// It uses the same apps the Instagram lock was set up with (LockStore.selection) but a
/// Screen Time store of its own, so starting or ending a focus session never changes
/// the main lock, or the pollen it earns.
enum FocusLock {
    private static let store = ManagedSettingsStore(named: ManagedSettingsStore.Name("focus"))
    private static let doneAlertID = "focus.done"

    /// Whether there are apps to lock: Screen Time is allowed and at least one app was picked.
    static var canLock: Bool {
        guard AuthorizationCenter.shared.authorizationStatus == .approved, let s = LockStore.selection else { return false }
        return !s.applicationTokens.isEmpty || !s.categoryTokens.isEmpty
    }

    /// Locks the apps. False when there is nothing to lock (the session then needs Nectar on screen).
    static func begin() -> Bool {
        guard canLock, let s = LockStore.selection else { return false }
        store.shield.applications = s.applicationTokens.isEmpty ? nil : s.applicationTokens
        store.shield.applicationCategories = s.categoryTokens.isEmpty ? nil : .specific(s.categoryTokens)
        return true
    }

    static var isOn: Bool { store.shield.applications != nil || store.shield.applicationCategories != nil }

    static func end() {
        store.shield.applications = nil
        store.shield.applicationCategories = nil
    }

    /// A notification for the moment the timer runs out. Never asks for permission.
    static func scheduleDoneAlert(at date: Date, title: String) {
        let seconds = date.timeIntervalSinceNow
        guard seconds > 1 else { return }
        let content = UNMutableNotificationContent()
        content.title = String(localized: "Focus done")
        content.body = title
        content.sound = .default
        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: seconds, repeats: false)
        UNUserNotificationCenter.current().add(UNNotificationRequest(identifier: doneAlertID, content: content, trigger: trigger))
    }

    static func cancelDoneAlert() {
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: [doneAlertID])
    }
}
