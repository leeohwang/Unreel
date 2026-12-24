import Foundation
import UserNotifications

/// Schedules the hive's local notifications. Message alerts are separate and never touched here.
@MainActor
enum GameAlerts {
    /// Every hive notification's identifier starts with this.
    nonisolated static let prefix = "nectar."

    private static let enabledKey = "nectar.alertsEnabled"
    /// The last list asked for, kept so it can be scheduled again once permission is given.
    private static var latest: [PlannedAlert] = []
    /// Identifiers that should be pending right now.
    private static var wanted: Set<String> = []
    /// What was last scheduled. Nil means the next sync must do the work.
    private static var scheduled: [String]?

    /// The user's choice in the hive's settings.
    static var enabled: Bool {
        get { UserDefaults.standard.object(forKey: enabledKey) as? Bool ?? true }
        set { UserDefaults.standard.set(newValue, forKey: enabledKey) }
    }

    /// Makes the pending hive notifications exactly `alerts`. Never asks for permission.
    static func sync(_ alerts: [PlannedAlert]) {
        latest = alerts
        let now = Date()
        let upcoming = enabled ? alerts.filter { $0.fireAt.timeIntervalSince(now) > 1 } : []
        let signature = upcoming.map { "\($0.id)@\(Int(($0.fireAt.timeIntervalSince1970 / 60).rounded()))" }
        guard signature != scheduled else { return }
        scheduled = signature
        wanted = Set(upcoming.map { prefix + $0.id })

        let center = UNUserNotificationCenter.current()
        for alert in upcoming {
            let content = UNMutableNotificationContent()
            content.title = alert.title
            content.body = alert.body
            content.sound = .default
            // Adding a request replaces the pending one with the same identifier.
            let trigger = UNTimeIntervalNotificationTrigger(timeInterval: alert.fireAt.timeIntervalSince(now), repeats: false)
            center.add(UNNotificationRequest(identifier: prefix + alert.id, content: content, trigger: trigger)) { error in
                guard error != nil else { return }
                // Most likely not allowed yet: try again at the next sync.
                Task { @MainActor in scheduled = nil }
            }
        }
        Task { await removeUnwanted() }
    }

    /// Compares with `wanted` only after the pending list arrives, so a newer sync is never undone.
    private static func removeUnwanted() async {
        let center = UNUserNotificationCenter.current()
        let pending = await center.pendingNotificationRequests().map(\.identifier)
        let stale = pending.filter { $0.hasPrefix(prefix) && !wanted.contains($0) }
        if !stale.isEmpty { center.removePendingNotificationRequests(withIdentifiers: stale) }
    }

    /// Asks for permission (iOS shows its prompt only once), then schedules what was waiting for it.
    static func requestPermission() async -> Bool {
        let granted = (try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound])) ?? false
        if granted {
            scheduled = nil
            sync(latest)
        }
        return granted
    }

    static func status() async -> UNAuthorizationStatus {
        await UNUserNotificationCenter.current().notificationSettings().authorizationStatus
    }
}
