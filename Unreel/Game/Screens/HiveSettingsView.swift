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
        NavigationStack {
            Form {
                targetsSection
                healthSection
                notificationsSection
                pollenSection
                introSection
            }
            .navigationTitle("Hive settings")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
        // Also runs on coming back from the Settings app.
        .task(id: scenePhase) { permission = await GameAlerts.status() }
    }

    private var targetsSection: some View {
        Section {
            SleepTargetRows()
            Stepper(value: stepGoal, in: 1000...30000, step: 500) {
                LabeledContent("Step goal") { Text("\(game.state.targets.stepGoal)") }
            }
        } header: {
            Text("Your targets")
        } footer: {
            Text("Your sleep is only ever compared with your own targets and your own averages.")
        }
    }

    private var stepGoal: Binding<Int> {
        Binding(get: { game.state.targets.stepGoal }, set: { new in
            var targets = game.state.targets
            targets.stepGoal = new
            game.setTargets(targets)
        })
    }

    @ViewBuilder
    private var healthSection: some View {
        Section {
            if !HealthData.isAvailable {
                Text("Apple Health isn't available on this device.")
            } else if healthAsked {
                Label("Apple Health is set up", systemImage: "heart.fill")
            } else {
                HealthConnectButton { healthAsked = HealthData.hasAsked }
            }
        } header: {
            Text("Apple Health")
        } footer: {
            if healthAsked {
                Text("iOS doesn't tell Nectar whether you allowed reading. If your sleep isn't showing, open the Settings app, go to Health > Data Access & Devices, choose Nectar, and turn everything on.")
            } else {
                Text("Sleep from Apple Watch, WHOOP, Garmin and others reaches Nectar through Apple Health. It stays on this phone.")
            }
        }
    }

    private var notificationsSection: some View {
        Section {
            Toggle("Hive notifications", isOn: alertsBinding)
            if alertsOn, permission == .notDetermined {
                Button("Allow notifications") { askPermission() }
            }
            if alertsOn, permission == .denied {
                Button("Open the Settings app") {
                    if let url = URL(string: UIApplication.openSettingsURLString) {
                        UIApplication.shared.open(url)
                    }
                }
            }
        } header: {
            Text("Notifications")
        } footer: {
            if alertsOn, permission == .denied {
                Text("Notifications are turned off for Nectar in the Settings app. Turn them on there to hear from the hive.")
            } else {
                Text("At most three a day, and never after your bedtime. This doesn't change your Instagram message alerts.")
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

    private var pollenSection: some View {
        Section("How pollen works") {
            Text("Every hour the Instagram lock is on, day or night, your bees gather pollen, and pollen raises new bees. You can set up the lock in the Instagram settings.")
        }
    }

    @ViewBuilder
    private var introSection: some View {
        if game.state.introDone {
            Section {
                Button("Replay the intro") {
                    dismiss()
                    Task {
                        // The sheet has to be gone first.
                        try? await Task.sleep(nanoseconds: 700_000_000)
                        IntroDirector.shared.startStory()
                    }
                }
            } footer: {
                Text("Plays the story and the wasp raid again over your hive. It is only a show: nothing in your hive changes.")
            }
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
            LabeledContent("Sleep goal") {
                Text("\(game.state.targets.goalHours.formatted()) hours")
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
                Label("Connect Apple Health", systemImage: "heart.fill")
            }
            .disabled(working)
            if failed {
                Text("Apple Health couldn't be opened. Please try again in a moment.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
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
