import FamilyControls
import SwiftUI
import UIKit
import WebKit

/// The Instagram side's settings. Opens over the game in landscape (two columns of
/// cards) and over Instagram in portrait (one column).
struct SettingsView: View {
    @EnvironmentObject private var settings: AppSettings
    @EnvironmentObject private var rulesStore: RulesStore
    @Environment(\.dismiss) private var dismiss
    @Environment(\.verticalSizeClass) private var verticalSizeClass
    @State private var confirmLogout = false
    @State private var alertsDenied = false

    private let limitOptions = [0, 10, 15, 20, 30, 45, 60, 90]

    /// One layout for both directions, so the cards keep their state if the phone turns.
    private var columns: AnyLayout {
        verticalSizeClass == .compact
            ? AnyLayout(HStackLayout(alignment: .top, spacing: 14))
            : AnyLayout(VStackLayout(spacing: 14))
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                GameHeader(title: Text("Settings"), onClose: { dismiss() })
                ScrollView {
                    columns {
                        VStack(spacing: 14) {
                            statsCard
                            blockingCard
                            MessageAlertsCard(showDenied: $alertsDenied)
                        }
                        .frame(maxWidth: .infinity)
                        VStack(spacing: 14) {
                            LockCard()
                            aboutCard
                            logoutButton
                        }
                        .frame(maxWidth: .infinity)
                    }
                    .padding(14)
                }
            }
            .background(GameBackdrop())
            .gameConfirm(isPresented: $confirmLogout, title: Text("Log out and clear website data?"),
                         message: Text("Close and reopen the app afterwards."), confirm: Text("Log out"),
                         confirmColor: GameUI.Palette.red, cancel: Text("Cancel")) { logout() }
            .gameConfirm(isPresented: $alertsDenied, title: Text("Notifications are off for Unreel"),
                         confirm: Text("Open Settings"), cancel: Text("Cancel")) { SystemSettings.open() }
            .toolbar(.hidden, for: .navigationBar)
        }
    }

    private var statsCard: some View {
        JournalCard {
            NavigationLink {
                StatsView(embedded: true)
            } label: {
                SettingsRow(symbol: "chart.bar.fill", color: GameUI.Palette.blue, title: Text("Your stats"))
            }
            .buttonStyle(GameRowStyle())
            .accessibilityHint(Text("How many Reels you skipped and the time you saved. Stored only on this iPhone."))
        }
    }

    private var blockingCard: some View {
        JournalCard {
            Text("Blocking").font(GameUI.font(18))
                .accessibilityAddTraits(.isHeader)
            Toggle("Block home feed", isOn: $settings.blockFeed)
                .accessibilityHint(Text("Reels and Explore are always blocked. With the feed blocked, the app opens to your messages. With it on, you see posts from people you follow, without Reels or suggested posts."))
            Toggle("Play Reels friends send", isOn: $settings.allowDmReels)
                .accessibilityHint(Text("A Reel someone sends you in a chat plays. Swiping to more Reels takes you back to the chat."))
            HStack(spacing: 8) {
                Text("Daily limit")
                    .accessibilityHidden(true)
                Spacer(minLength: 8)
                Picker("Daily limit", selection: $settings.dailyLimitMinutes) {
                    ForEach(limitOptions, id: \.self) { minutes in
                        Text(minutes == 0 ? "Off" : "\(minutes) min").tag(minutes)
                    }
                }
                .pickerStyle(.menu)
                .labelsHidden()
                .tint(GameUI.Palette.header)
                .accessibilityHint(Text("After this much time in the app each day, you'll see a reminder to stop."))
            }
        }
        .font(GameUI.font(16))
        .tint(GameUI.Palette.honey)
    }

    private var aboutCard: some View {
        JournalCard {
            Toggle("Share anonymous stats", isOn: $settings.shareStats)
                .accessibilityHint(Text("Once a day, sends a count of how many Reels were blocked, so we can see if Unreel helps people. No account, content or identifier is ever sent."))
            Link(destination: Config.privacyPolicyURL) {
                SettingsRow(symbol: "hand.raised.fill", color: GameUI.Palette.blue, title: Text("Privacy policy"), trailing: "arrow.up.right")
            }
            .buttonStyle(GameRowStyle())
            Link(destination: Config.reportProblemURL(rulesVersion: rulesStore.rules.version)) {
                SettingsRow(symbol: "exclamationmark.bubble.fill", color: GameUI.Palette.red, title: Text("Report a problem"), trailing: "arrow.up.right")
            }
            .buttonStyle(GameRowStyle())
            GameFactRow(symbol: "shield.fill", color: GameUI.Palette.green, title: Text("Blocking rules"),
                        value: Text(verbatim: "v\(rulesStore.rules.version)"))
            // The one line of small print that stays: it is a disclaimer, not a subtitle.
            Text("Not affiliated with Instagram or Meta.")
                .font(GameUI.font(12, weight: .bold))
        }
        .font(GameUI.font(16))
        .tint(GameUI.Palette.honey)
    }

    private var logoutButton: some View {
        Button("Log out of Instagram", role: .destructive) { confirmLogout = true }
            .buttonStyle(ChunkyButtonStyle(color: GameUI.Palette.red, isWide: true))
    }

    private func logout() {
        let store = WKWebsiteDataStore.default()
        store.removeData(ofTypes: WKWebsiteDataStore.allWebsiteDataTypes(), modifiedSince: .distantPast) {}
    }
}

// MARK: Rows

/// A row that is one big button: a symbol, a name and an arrow. Use with `GameRowStyle`.
private struct SettingsRow: View {
    let symbol: String
    let color: Color
    let title: Text
    var trailing: String = "chevron.right"

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: symbol)
                .font(.system(size: 20, weight: .heavy))
                .foregroundStyle(color)
                .frame(width: 30)
                .accessibilityHidden(true)
            title
                .font(GameUI.font(16))
                .multilineTextAlignment(.leading)
            Spacer(minLength: 8)
            Image(systemName: trailing)
                .font(.system(size: 14, weight: .black))
                .foregroundStyle(GameUI.Palette.header)
                .accessibilityHidden(true)
        }
        .foregroundStyle(Art.ink)
        .frame(minHeight: 40)
        .contentShape(Rectangle())
    }
}

/// Something is wrong: a red symbol and a few words. VoiceOver gets the whole story.
private struct SettingsWarning: View {
    let title: Text
    let explanation: Text

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: "exclamationmark.triangle.fill")
                .font(.system(size: 18, weight: .heavy))
                .foregroundStyle(GameUI.Palette.red)
                .frame(width: 30)
            title.font(GameUI.font(14))
            Spacer(minLength: 0)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(explanation)
    }
}

// MARK: Message alerts

/// Turns message alerts on, and shows whether iOS is giving the app background time at all.
private struct MessageAlertsCard: View {
    @State private var enabled = MessageAlerts.isEnabled
    /// Asks on the whole page: iOS has notifications off for the app.
    @Binding var showDenied: Bool
    @State private var refreshStatus = UIApplication.shared.backgroundRefreshStatus

    var body: some View {
        JournalCard {
            Toggle("Message alerts", isOn: enabledBinding)
                .font(GameUI.font(16))
                .tint(GameUI.Palette.honey)
                .accessibilityHint(Text("Unreel checks your messages when iOS lets it run in the background, so alerts can be an hour or more late, and stop if you swipe Unreel away. Keeping your iPhone charging overnight gives it more chances. The check happens on this iPhone; nothing is sent anywhere. For instant alerts, keep the Instagram app and lock it with Screen Time below."))
            // Without this, a late alert looks like a broken one.
            Text("Can be hours late")
                .font(GameUI.font(13, weight: .bold))
                .accessibilityHidden(true)
            if enabled && refreshStatus != .available {
                SettingsWarning(
                    title: Text("Background App Refresh is off"),
                    explanation: Text("Background App Refresh is off for Unreel, so it can't check. Turn it on in the Settings app under General > Background App Refresh."))
                Button("Open Settings") { SystemSettings.open() }
                    .buttonStyle(ChunkyButtonStyle(color: GameUI.Palette.blue, size: .small))
            }
            if enabled { status }
        }
        .onReceive(NotificationCenter.default.publisher(for: UIApplication.backgroundRefreshStatusDidChangeNotification)) { _ in
            refreshStatus = UIApplication.shared.backgroundRefreshStatus
        }
    }

    @ViewBuilder
    private var status: some View {
        if let run = MessageAlerts.lastBackgroundRun {
            GameFactRow(symbol: "clock.fill", color: GameUI.Palette.blue, title: Text("Last checked"),
                        value: Text(verbatim: run.date.formatted(.relative(presentation: .named))))
            GameFactRow(symbol: "arrow.clockwise", color: GameUI.Palette.green, title: Text("Checks"),
                        value: Text(verbatim: "\(run.count)"))
            if let problem = Self.problem(run.result) {
                SettingsWarning(title: problem.title, explanation: problem.explanation)
            }
        } else {
            GameFactRow(symbol: "clock.fill", color: GameUI.Palette.blue, title: Text("Last checked"),
                        value: Text("Not yet"))
        }
    }

    private static func problem(_ result: String) -> (title: Text, explanation: Text)? {
        switch result {
        case MessageAlerts.Outcome.loggedOut.rawValue:
            return (Text("Log in to Instagram"),
                    Text("The last check found you logged out. Open Unreel and log in to Instagram."))
        case MessageAlerts.Outcome.timedOut.rawValue:
            return (Text("Inbox didn't load"),
                    Text("The last check couldn't load your inbox in time. It will try again."))
        case MessageAlerts.Outcome.pageChanged.rawValue:
            return (Text("Waiting for a fix"),
                    Text("Instagram changed its inbox page. A fix will arrive automatically."))
        default:
            return nil
        }
    }

    private var enabledBinding: Binding<Bool> {
        Binding(
            get: { enabled },
            set: { on in
                if on {
                    enabled = true
                    Task {
                        if !(await MessageAlerts.turnOn()) {
                            enabled = false
                            showDenied = true
                        }
                    }
                } else {
                    enabled = false
                    MessageAlerts.turnOff()
                }
            })
    }
}

/// This app's page in the Settings app.
@MainActor
private enum SystemSettings {
    static func open() {
        if let url = URL(string: UIApplication.openSettingsURLString) { UIApplication.shared.open(url) }
    }
}

// MARK: Screen Time

/// Locks the real Instagram app so the only way in is this one. Apple's Screen Time
/// prompt and app list both appear over this screen. Only the optional jump from
/// Instagram needs the Shortcuts app, because Apple doesn't let apps create automations.
private struct LockCard: View {
    @StateObject private var lock = LockModel()
    @State private var guide: SetupGuideView.Guide?

    var body: some View {
        JournalCard {
            Text("Screen Time").font(GameUI.font(18))
                .accessibilityAddTraits(.isHeader)
            Toggle("Lock the Instagram app", isOn: enabledBinding)
                .font(GameUI.font(16))
                .tint(GameUI.Palette.honey)
                .accessibilityHint(Text("In Apple's list, open Social and tick Instagram (Apple doesn't let apps pick it for you). Opening Instagram then shows a screen with an Open Unreel button. Its notifications still arrive, so you won't miss messages."))
            if lock.enabled {
                if lock.hasApps {
                    GameFactRow(symbol: "lock.fill", color: GameUI.Palette.green, title: Text("Instagram is locked"),
                                value: Text(Image(systemName: "checkmark")), spokenValue: Text("On"))
                    Button("Change locked apps") { lock.showPicker = true }
                        .buttonStyle(ChunkyButtonStyle(color: GameUI.Palette.honey, size: .small, isWide: true))
                } else {
                    Button("Choose Instagram") { lock.showPicker = true }
                        .buttonStyle(ChunkyButtonStyle(size: .small, isWide: true))
                }
            }
            Button { guide = .lock } label: {
                SettingsRow(symbol: "play.rectangle.fill", color: GameUI.Palette.blue, title: Text("Show me how"))
            }
            .buttonStyle(GameRowStyle())
            Button { guide = .redirect } label: {
                SettingsRow(symbol: "arrow.uturn.right", color: GameUI.Palette.green, title: Text("Open Unreel from Instagram"))
            }
            .buttonStyle(GameRowStyle())
            .accessibilityHint(Text("A Shortcuts automation can take you from Instagram straight to Unreel, without the lock screen. Apple only lets you create it yourself in the Shortcuts app. Takes about a minute."))
        }
        // On the card, not inside it: its contents are forced to light mode.
        .familyActivityPicker(isPresented: $lock.showPicker, selection: $lock.selection)
        .alert("Couldn't turn on the lock", isPresented: Binding(
            get: { lock.errorText != nil }, set: { if !$0 { lock.errorText = nil } })) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(lock.errorText ?? "")
        }
        .sheet(item: $guide) { which in
            if which == .redirect {
                SetupGuideView(guide: which, finishTitle: "Open Shortcuts") {
                    if let url = URL(string: "shortcuts://") { UIApplication.shared.open(url) }
                }
            } else {
                SetupGuideView(guide: which)
            }
        }
    }

    private var enabledBinding: Binding<Bool> {
        Binding(
            get: { lock.enabled },
            set: { on in
                if on { Task { await lock.turnOn() } } else { lock.turnOff() }
            })
    }
}
