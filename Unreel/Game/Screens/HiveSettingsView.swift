import SwiftUI
import UIKit
import UserNotifications

/// The game's settings: sleep targets, Apple Health and notifications.
struct HiveSettingsView: View {
    @EnvironmentObject private var game: GameStore
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var scenePhase

    @State private var alertsOn = GameAlerts.enabled
    @State private var permission: UNAuthorizationStatus?
    @State private var healthAsked = HealthData.hasAsked

    init() {}

    var body: some View {
        VStack(spacing: 0) {
            GameHeader(title: Text("Hive settings"), onClose: { dismiss() })
            ScrollView {
                HStack(alignment: .top, spacing: 14) {
                    targetsCard
                    VStack(spacing: 14) {
                        healthCard
                        notificationsCard
                        WinterButton { dismiss() }
                        introButton
                    }
                }
                .padding(14)
            }
        }
        .background(GameBackdrop())
        // Also runs on coming back from the Settings app.
        .task(id: scenePhase) { permission = await GameAlerts.status() }
    }

    private var targetsCard: some View {
        JournalCard {
            SleepTargetRows()
            Stepper(value: stepGoal, in: 1000...30000, step: 500) {
                HStack {
                    Text("Step goal")
                    Spacer(minLength: 8)
                    Text(verbatim: game.state.targets.stepGoal.formatted())
                }
            }
        }
        .font(GameUI.font(16))
        .tint(GameUI.Palette.header)
    }

    private var stepGoal: Binding<Int> {
        Binding(get: { game.state.targets.stepGoal }, set: { new in
            var targets = game.state.targets
            targets.stepGoal = new
            game.setTargets(targets)
        })
    }

    @ViewBuilder
    private var healthCard: some View {
        if HealthData.isAvailable {
            JournalCard {
                if healthAsked {
                    GameFactRow(symbol: "heart.fill", color: GameUI.Palette.red, title: Text("Apple Health"),
                                value: Text(Image(systemName: "checkmark")), spokenValue: Text("Set up"))
                    // iOS never says whether reading was allowed, so a missing night has to be fixed there.
                    Text("No sleep? Settings > Health")
                        .font(GameUI.font(13, weight: .bold))
                        .accessibilityHint(Text("In the Settings app, go to Health, Data Access & Devices, choose Nectar, and turn everything on."))
                } else {
                    HealthConnectButton { healthAsked = HealthData.hasAsked }
                        .buttonStyle(ChunkyButtonStyle(color: GameUI.Palette.red, isWide: true))
                }
            }
        }
    }

    private var notificationsCard: some View {
        JournalCard {
            Toggle("Notifications", isOn: alertsBinding)
                .font(GameUI.font(16))
                .tint(GameUI.Palette.green)
                .accessibilityHint(Text("At most three a day, and never after your bedtime."))
            if alertsOn, permission == .notDetermined {
                Button("Allow") { askPermission() }
                    .buttonStyle(ChunkyButtonStyle(isWide: true))
                    .accessibilityLabel(Text("Allow notifications"))
            }
            if alertsOn, permission == .denied {
                Button("Turn on in Settings") {
                    if let url = URL(string: UIApplication.openSettingsURLString) {
                        UIApplication.shared.open(url)
                    }
                }
                .buttonStyle(ChunkyButtonStyle(color: GameUI.Palette.blue, isWide: true))
            }
        }
    }

    private var alertsBinding: Binding<Bool> {
        Binding(get: { alertsOn }, set: { on in
            alertsOn = on
            GameAlerts.enabled = on
            GameAlerts.sync(game.state.plannedAlerts(now: Date()))
            if on { askPermission() }
        })
    }

    /// iOS shows its prompt only when the user hasn't answered it before.
    private func askPermission() {
        Task {
            if await GameAlerts.status() == .notDetermined {
                _ = await GameAlerts.requestPermission()
            }
            permission = await GameAlerts.status()
        }
    }

    @ViewBuilder
    private var introButton: some View {
        if game.state.introDone {
            Button("Replay intro") {
                dismiss()
                Task {
                    // The sheet has to be gone first.
                    try? await Task.sleep(nanoseconds: 700_000_000)
                    IntroDirector.shared.startStory()
                }
            }
            .buttonStyle(ChunkyButtonStyle(color: GameUI.Palette.honey, isWide: true))
            .accessibilityHint(Text("Only a show: nothing in your hive changes."))
        }
    }
}

/// Bedtime, wake time and sleep goal, as rows. Also used in the first day's welcome.
struct SleepTargetRows: View {
    @EnvironmentObject private var game: GameStore

    init() {}

    var body: some View {
        DatePicker("Bedtime", selection: time(\.bedtimeMinutes), displayedComponents: .hourAndMinute)
        DatePicker("Wake time", selection: time(\.wakeMinutes), displayedComponents: .hourAndMinute)
        Stepper(value: goalHours, in: 5...10, step: 0.5) {
            HStack {
                Text("Sleep goal")
                Spacer(minLength: 8)
                Text(verbatim: "\(game.state.targets.goalHours.formatted())h")
                    .accessibilityLabel(Text("\(game.state.targets.goalHours.formatted()) hours"))
            }
        }
    }

    private var goalHours: Binding<Double> {
        Binding(get: { game.state.targets.goalHours }, set: { new in
            var targets = game.state.targets
            targets.goalHours = new
            game.setTargets(targets)
        })
    }

    /// Minutes after midnight, shown as a time today.
    private func time(_ minutes: WritableKeyPath<SleepTargets, Int>) -> Binding<Date> {
        Binding(get: {
            let m = game.state.targets[keyPath: minutes]
            return Calendar.current.date(bySettingHour: m / 60, minute: m % 60, second: 0, of: Date()) ?? Date()
        }, set: { date in
            let c = Calendar.current.dateComponents([.hour, .minute], from: date)
            var targets = game.state.targets
            targets[keyPath: minutes] = (c.hour ?? 0) * 60 + (c.minute ?? 0)
            game.setTargets(targets)
        })
    }
}

/// Opens Apple's Health permission screen, then lets the hive use what it can read.
struct HealthConnectButton: View {
    @EnvironmentObject private var game: GameStore
    private let onConnected: () async -> Void
    @State private var working = false
    @State private var failed = false

    init(onConnected: @escaping () async -> Void) {
        self.onConnected = onConnected
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Button {
                connect()
            } label: {
                Label("Apple Health", systemImage: "heart.fill")
            }
            .accessibilityLabel(Text("Connect Apple Health"))
            .accessibilityHint(Text("Sleep from your tracker reaches the hive through Apple Health. It stays on this phone."))
            .disabled(working)
            if failed {
                Text("Couldn't open. Try again.")
                    .font(GameUI.font(13, weight: .bold))
                    .foregroundStyle(GameUI.Palette.red)
            }
        }
    }

    private func connect() {
        working = true
        failed = false
        Task {
            if await HealthData.requestAccess() {
                await game.appBecameActive()
                await onConnected()
            } else {
                failed = true
            }
            working = false
        }
    }
}
