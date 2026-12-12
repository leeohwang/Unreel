import SwiftUI

@main
struct UnreelApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @StateObject private var stats = StatsStore()
    @StateObject private var settings = AppSettings()
    @StateObject private var rules = RulesStore()
    @Environment(\.scenePhase) private var scenePhase

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(stats)
                .environmentObject(settings)
                .environmentObject(rules)
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .background {
                MessageAlerts.schedule()
                #if DEBUG
                MessageAlerts.debugCheckInBackgroundIfAsked()
                #endif
            }
            guard phase == .active else { return }
            MessageAlerts.appBecameActive()
            LockModel.restoreOnLaunch()
            if LockStore.takeShieldOpen() { DeepLink.shared.pendingPath = LockStore.shieldLandingPath }
            Task { await rules.refresh() }
            Analytics.sendDailySummaryIfNeeded(stats: stats, settings: settings, rules: rules.rules)
        }
    }
}
