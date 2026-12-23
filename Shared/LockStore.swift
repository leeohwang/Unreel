import FamilyControls
import Foundation
import ManagedSettings

/// Screen Time lock on the real Instagram app, shared by the app and its two
/// extensions (shield screen, shield buttons) through an App Group.
///
/// - The user picks the apps to lock (Instagram) with Apple's FamilyActivityPicker;
///   Unreel only ever sees opaque tokens, never which apps they are.
/// - Locked apps still deliver their notifications. Opening one shows Unreel's
///   shield, whose button opens Unreel (iOS 26.5+; a notification on older iOS).
///   There's no way around it from the shield: posting happens in Unreel.
enum LockStore {
    static let appGroup = "group.com.leeohwang.unreel"

    static var defaults: UserDefaults { UserDefaults(suiteName: appGroup) ?? .standard }
    private static let store = ManagedSettingsStore(named: ManagedSettingsStore.Name("unreel"))

    static var isEnabled: Bool {
        get { defaults.bool(forKey: "lock.enabled") }
        set { defaults.set(newValue, forKey: "lock.enabled") }
    }

    static var selection: FamilyActivitySelection? {
        get {
            defaults.data(forKey: "lock.selection")
                .flatMap { try? JSONDecoder().decode(FamilyActivitySelection.self, from: $0) }
        }
        set { defaults.set(newValue.flatMap { try? JSONEncoder().encode($0) }, forKey: "lock.selection") }
    }

    /// Shields the chosen apps (and categories). Web domains are left alone on
    /// purpose: shielding instagram.com would also block Unreel's own web view.
    static func applyShield() {
        guard isEnabled, let selection else { return clearShield() }
        store.shield.applications = selection.applicationTokens.isEmpty ? nil : selection.applicationTokens
        store.shield.applicationCategories = selection.categoryTokens.isEmpty
            ? nil : .specific(selection.categoryTokens)
    }

    /// Where Unreel opens after the shield's "Open Unreel" button.
    static let shieldLandingPath = "/direct/inbox/"

    /// Set by the shield's button just before it opens Unreel (iOS 26.5+), so Unreel
    /// knows to go to your messages. See `takeShieldOpen()`.
    static var shieldOpenedAt: Date? {
        get { defaults.object(forKey: "shield.openedAt") as? Date }
        set { defaults.set(newValue, forKey: "shield.openedAt") }
    }

    /// True once if Unreel was just opened from the shield's button.
    static func takeShieldOpen() -> Bool {
        guard let at = shieldOpenedAt else { return false }
        shieldOpenedAt = nil
        return Date().timeIntervalSince(at) < 30
    }

    /// Since when the lock has been on with at least one app picked, or nil while
    /// it is off. Every locked hour earns pollen in the hive.
    static var lockedSince: Date? {
        get { defaults.object(forKey: "lock.since") as? Date }
        set { defaults.set(newValue, forKey: "lock.since") }
    }

    /// Keeps `lockedSince` in step with the lock. Call after anything that changes it.
    static func noteLockState(now: Date = Date()) {
        let hasApps = selection.map { !$0.applicationTokens.isEmpty || !$0.categoryTokens.isEmpty } ?? false
        if isEnabled && hasApps {
            if lockedSince == nil { lockedSince = now }
        } else {
            lockedSince = nil
        }
    }

    static func clearShield() {
        store.shield.applications = nil
        store.shield.applicationCategories = nil
    }

}
