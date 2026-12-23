import SwiftUI
import UserNotifications

/// The hive wakes: today's vigor, last night's sleep, and what happened while you were away.
/// On a new hive's first day it is a welcome instead.
struct MorningReportView: View {
    let report: MorningReport

    @EnvironmentObject private var game: GameStore
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var tilt: Double = 0
    @State private var awake = false
    @State private var healthAsked = HealthData.hasAsked
    /// Sleep found after connecting Apple Health from this screen.
    @State private var lateSleep: SleepSummary?
    @State private var permission: UNAuthorizationStatus?

    init(report: MorningReport) {
        self.report = report
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 20) {
                WakingComb(tilt: tilt, color: report.isFirstDay || !awake ? Art.Resource.honey.color : Art.color(vigor.level))
                    .padding(.top, 32)
                if report.isFirstDay {
                    welcome
                } else {
                    morning
                        .opacity(awake ? 1 : 0)
                        .offset(y: awake ? 0 : 12)
                }
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 24)
        }
        .safeAreaInset(edge: .bottom) {
            Button {
                dismiss()
            } label: {
                Text("Start the day")
                    .font(.headline)
                    .foregroundStyle(Art.ink)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 6)
            }
            .buttonStyle(.borderedProminent)
            .tint(Art.Resource.nectar.color)
            .padding(.horizontal, 20)
            .padding(.vertical, 10)
            .background(.bar)
        }
        .background { HiveBackdrop() }
        .task { await wakeUp() }
        .task { permission = await GameAlerts.status() }
    }

    /// The shake signal: a worker's quick buzz that wakes the comb, which then settles.
    private func wakeUp() async {
        guard !awake else { return }
        if !reduceMotion {
            try? await Task.sleep(for: .milliseconds(350))
            for angle in [9.0, -9, 8, -8, 7, -7, 5, -5, 3, -3, 0] {
                withAnimation(.easeInOut(duration: 0.09)) { tilt = angle }
                try? await Task.sleep(for: .milliseconds(90))
            }
        }
        withAnimation(.easeOut(duration: 0.5)) { awake = true }
    }

    // MARK: A normal morning

    /// Today's vigor as it is now: sleep that syncs late can raise it above the report's.
    private var vigor: Vigor {
        if let current = game.state.vigor, current.day == report.day { return current }
        return report.vigor
    }

    private var sleep: SleepSummary? { lateSleep ?? report.sleep }

    @ViewBuilder
    private var morning: some View {
        VStack(spacing: 20) {
            vigorHeader
            if let sleep { sleepCard(sleep) }
            if report.sleep == nil, HealthData.isAvailable { healthCard }
            awayCard
            ColonyReportCard(colony: report.colony)
        }
    }

    private var vigorHeader: some View {
        VStack(spacing: 6) {
            Text("Good morning")
                .font(.subheadline)
                .foregroundStyle(.secondary)
            Text(vigor.level.name)
                .font(.system(.largeTitle, design: .rounded).bold())
                .foregroundStyle(Art.color(vigor.level))
            HStack(spacing: 12) {
                Text("\(multiplier) vigor")
                    .font(.headline)
                if sleep != nil {
                    Text("Score \(vigor.score) out of 100")
                        .foregroundStyle(.secondary)
                }
            }
            Text(vigorLine)
                .multilineTextAlignment(.center)
                .padding(.top, 4)
        }
        .accessibilityElement(children: .combine)
    }

    private var multiplier: String {
        vigor.level.multiplier.formatted(.number.precision(.fractionLength(0...2))) + "x"
    }

    private var vigorLine: LocalizedStringKey {
        if vigor.level == .resting { return "Resting: the hive works at its normal pace today." }
        return "Building, ripening and hatching all run at \(multiplier) speed today."
    }

    private func sleepCard(_ sleep: SleepSummary) -> some View {
        ReportCard(title: "Last night") {
            ReportRow(value: duration(sleep.asleepSeconds)) {
                Image(systemName: "moon.zzz.fill").foregroundStyle(.indigo)
            } label: {
                Text(sleep.source == .health ? "Time asleep" : "Time in bed")
            }
            ReportRow(value: sleep.bedtime.formatted(date: .omitted, time: .shortened)) {
                Image(systemName: "bed.double.fill").foregroundStyle(.indigo)
            } label: {
                Text(sleep.source == .health ? "Fell asleep" : "Went to bed")
            }
            ReportRow(value: sleep.wake.formatted(date: .omitted, time: .shortened)) {
                Image(systemName: "sunrise.fill").foregroundStyle(.orange)
            } label: {
                Text("Woke up")
            }
            Text(sleep.source == .health ? "From Apple Health." : "From when you put the hive to bed.")
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
    }

    private func duration(_ seconds: TimeInterval) -> String {
        let minutes = Int((seconds / 60).rounded())
        return "\(minutes / 60) hr \(minutes % 60) min"
    }

    @ViewBuilder
    private var healthCard: some View {
        if !healthAsked {
            ReportCard(title: "Let your sleep power the hive") {
                connectHealth
            }
        } else if sleep == nil {
            Text("Apple Health has no sleep to show for last night yet. If it arrives later today, it can still raise your vigor.")
                .font(.footnote)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
    }

    // MARK: While you were away

    @ViewBuilder
    private var awayCard: some View {
        let tally = report.tally
        let honey = Int(tally.honeyRipened)
        let pollen = Int(tally.pollenEarned)
        let reserves = Int(tally.reservesUsed)
        ReportCard(title: "While you were away") {
            if honey > 0 {
                ReportRow(value: "+\(honey)") { ResourceIcon(resource: .honey) } label: { Text("Honey ripened") }
            }
            if pollen > 0 {
                ReportRow(value: "+\(pollen)") { ResourceIcon(resource: .pollen) } label: { Text("Pollen earned") }
            }
            if tally.beesHatched > 0 {
                ReportRow(value: "+\(tally.beesHatched)") { ResourceIcon(resource: .bees) } label: { Text("Bees hatched") }
            }
            if !tally.buildsFinished.isEmpty {
                ReportRow(value: tally.buildsFinished.map(\.name).joined(separator: ", ")) {
                    Image(systemName: "hammer.fill").foregroundStyle(.brown)
                } label: {
                    Text("Finished")
                }
            }
            if report.nightShiftKept {
                Text("You put the hive to bed on time, so the night shift worked at double speed.")
            }
            if reserves > 0 {
                Text("The hive used \(reserves) honey from its reserves to protect your streak.")
            }
            if tally.streakLost {
                Text("Your streak came to an end, and that's all right. A new one starts with the next thing you finish.")
            }
            if report.streak > 0 {
                ReportRow(value: report.streak == 1 ? "1 day" : "\(report.streak) days") {
                    Image(systemName: "flame.fill").foregroundStyle(.orange)
                } label: {
                    Text("Current streak")
                }
            }
            if honey == 0, pollen == 0, reserves == 0, tally.beesHatched == 0, tally.buildsFinished.isEmpty,
               !report.nightShiftKept, !tally.streakLost {
                Text("All was calm in the hive.")
                    .foregroundStyle(.secondary)
            }
        }
    }

    // MARK: The first day

    @ViewBuilder
    private var welcome: some View {
        Text("Welcome to your hive")
            .font(.system(.largeTitle, design: .rounded).bold())
            .multilineTextAlignment(.center)

        ReportCard(title: "How it works") {
            welcomeLine("checklist", .green, "Finish real tasks to send foragers out for nectar.")
            welcomeLine("hexagon.fill", Art.Resource.honey.color, "Nectar ripens into honey, which builds your hive.")
            welcomeLine("moon.zzz.fill", .indigo, "Sleep well and the hive works faster the next day.")
            welcomeLine("lock.fill", Art.Resource.pollen.color, "Every hour Instagram stays locked helps raise new bees.")
        }

        ReportCard(title: "Your sleep targets") {
            SleepTargetRows()
        }

        if HealthData.isAvailable {
            ReportCard(title: "Apple Health") {
                if healthAsked {
                    Label("Apple Health is set up", systemImage: "checkmark.circle.fill")
                } else {
                    connectHealth
                }
            }
        }

        ReportCard(title: "Notifications") {
            if permission == .authorized {
                Label("Notifications are on", systemImage: "checkmark.circle.fill")
            } else if permission == .denied {
                Text("Notifications are off. You can turn them on for Nectar in the Settings app.")
            } else {
                Button {
                    Task {
                        _ = await GameAlerts.requestPermission()
                        permission = await GameAlerts.status()
                    }
                } label: {
                    Label("Allow notifications", systemImage: "bell.fill")
                }
                .buttonStyle(.bordered)
            }
            Text("Hear when a build is done or foragers return. At most three a day, and never after your bedtime.")
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
    }

    private func welcomeLine(_ symbol: String, _ color: Color, _ text: LocalizedStringKey) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 12) {
            Image(systemName: symbol)
                .foregroundStyle(color)
                .frame(width: 24)
                .accessibilityHidden(true)
            Text(text)
        }
    }

    @ViewBuilder
    private var connectHealth: some View {
        HealthConnectButton {
            if !report.isFirstDay { lateSleep = await HealthData.lastNight(now: Date()) }
            healthAsked = HealthData.hasAsked
        }
        .buttonStyle(.bordered)
        Text("Sleep from Apple Watch, WHOOP, Garmin and others reaches Nectar through Apple Health. It stays on this phone.")
            .font(.footnote)
            .foregroundStyle(.secondary)
        Text("No tracker? Put the hive to bed at night and wake it here in the morning. Your vigor can then reach Steady.")
            .font(.footnote)
            .foregroundStyle(.secondary)
    }
}

// MARK: - Pieces

/// Seven cells of comb that jiggle together, neighbours in opposite directions.
private struct WakingComb: View {
    let tilt: Double
    let color: Color

    var body: some View {
        VStack(spacing: -10) {
            row(2, flip: false)
            row(3, flip: true)
            row(2, flip: false)
        }
        .accessibilityHidden(true)
    }

    private func row(_ count: Int, flip: Bool) -> some View {
        HStack(spacing: 2) {
            ForEach(0..<count, id: \.self) { i in
                CombCell()
                    .fill(color)
                    .frame(width: 42, height: 48)
                    .rotationEffect(.degrees((i % 2 == 0) == flip ? tilt : -tilt))
            }
        }
    }
}

/// A hexagon with a point at the top.
private struct CombCell: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.midX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.minY + rect.height * 0.25))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.minY + rect.height * 0.75))
        path.addLine(to: CGPoint(x: rect.midX, y: rect.maxY))
        path.addLine(to: CGPoint(x: rect.minX, y: rect.minY + rect.height * 0.75))
        path.addLine(to: CGPoint(x: rect.minX, y: rect.minY + rect.height * 0.25))
        path.closeSubpath()
        return path
    }
}

private struct HiveBackdrop: View {
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        (scheme == .dark ? Art.combDark : Art.comb).ignoresSafeArea()
    }
}

struct ReportCard<Content: View>: View {
    let title: LocalizedStringKey
    let content: Content

    init(title: LocalizedStringKey, @ViewBuilder content: () -> Content) {
        self.title = title
        self.content = content()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(title)
                .font(.headline)
                .accessibilityAddTraits(.isHeader)
            content
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 18))
    }
}

struct ReportRow<Icon: View, Title: View>: View {
    let value: String
    let icon: Icon
    let label: Title

    init(value: String, @ViewBuilder icon: () -> Icon, @ViewBuilder label: () -> Title) {
        self.value = value
        self.icon = icon()
        self.label = label()
    }

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 12) {
            icon.frame(width: 24).accessibilityHidden(true)
            label
            Spacer(minLength: 12)
            Text(value)
                .fontWeight(.semibold)
                .multilineTextAlignment(.trailing)
        }
        .accessibilityElement(children: .combine)
    }
}
