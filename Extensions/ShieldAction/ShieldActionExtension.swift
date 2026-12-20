import ManagedSettings
import UserNotifications

/// What the shield's button does. "Open Unreel":
/// - iOS 26.5 and later: the shield opens Unreel itself (`.openParentalControlsApp`),
///   and leaves a note so Unreel lands on your messages.
/// - Older iOS: an extension can't open another app there, so it posts a notification
///   that opens Unreel on your messages when tapped.
final class ShieldActionExtension: ShieldActionDelegate {
    override func handle(action: ShieldAction, for application: ApplicationToken,
                         completionHandler: @escaping (ShieldActionResponse) -> Void) {
        respond(to: action, completionHandler)
    }

    override func handle(action: ShieldAction, for webDomain: WebDomainToken,
                         completionHandler: @escaping (ShieldActionResponse) -> Void) {
        completionHandler(.close)
    }

    override func handle(action: ShieldAction, for category: ActivityCategoryToken,
                         completionHandler: @escaping (ShieldActionResponse) -> Void) {
        respond(to: action, completionHandler)
    }

    private func respond(to action: ShieldAction, _ done: @escaping (ShieldActionResponse) -> Void) {
        guard action == .primaryButtonPressed else { return done(.close) }
        // `.openParentalControlsApp` (iOS 26.5+) is raw value 3. Built from the raw value so
        // the app still compiles with Xcode versions whose SDK doesn't name it yet.
        if #available(iOS 26.5, *), let openUnreel = ShieldActionResponse(rawValue: 3) {
            LockStore.shieldOpenedAt = Date()
            return done(openUnreel)
        }
        let content = UNMutableNotificationContent()
        content.title = String(localized: "Open Unreel")
        content.body = String(localized: "Tap here to open Unreel.")
        content.userInfo = ["path": LockStore.shieldLandingPath]
        let request = UNNotificationRequest(identifier: "unreel.open", content: content, trigger: nil)
        UNUserNotificationCenter.current().add(request) { _ in done(.close) }
    }
}
