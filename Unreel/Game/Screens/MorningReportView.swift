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
        // The waking hive on the left; what came of the night, and the button, on the right.
        HStack(spacing: 20) {
            VStack(spacing: 12) {
                title
                WakingComb(tilt: tilt, color: report.isFirstDay || !awake ? GameUI.Palette.honey : Art.color(vigor.level))
                if !report.isFirstDay { vigorHeader.modifier(Waking(awake: awake)) }
            }
            .frame(maxWidth: 300)
            VStack(spacing: 10) {
                ScrollView {
                    VStack(spacing: 12) {
                        if report.isFirstDay { welcome } else { morning.modifier(Waking(awake: awake)) }
                    }
                    .padding(.vertical, 14)
                }
                .scrollBounceBehavior(.basedOnSize)
                Button {
                    dismiss()
                } label: {
                    closeLabel
                }
                .buttonStyle(ChunkyButtonStyle(size: .large, isWide: true))
                .padding(.bottom, 10)
            }
        }
        .padding(.horizontal, 14)
        .background(GameBackdrop())
        .task { await wakeUp() }
        .task { permission = await GameAlerts.status() }
    }

    private var title: some View {
        (report.isFirstDay ? Text("Welcome!") : Text("Good morning!"))
            .font(GameUI.font(36))
            .foregroundStyle(.white)
            .gameOutline(width: 1.5)
            .lineLimit(1)
            .minimumScaleFactor(0.6)
            .accessibilityAddTraits(.isHeader)
    }

    private var closeLabel: Text {
        if report.isFirstDay { return Text("Start") }
        let tally = report.tally
        let earned = tally.honeyRipened >= 1 || tally.pollenEarned >= 1 || tally.beesHatched > 0
        return earned ? Text("Collect") : Text("OK")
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
        VStack(spacing: 12) {
            if let sleep { sleepCard(sleep) }
            HiveNewsCards(columns: 1)
            tallyTiles
            if report.sleep == nil, HealthData.isAvailable, !healthAsked { connectHealth }
        }
    }

    private var vigorHeader: some View {
        VStack(spacing: 4) {
            Text(verbatim: vigor.level.name)
                .font(GameUI.font(26))
                .foregroundStyle(.white)
                .gameOutline()
            HStack(spacing: 6) {
                Image(systemName: "bolt.fill").font(.system(size: 34, weight: .black))
                Text(verbatim: multiplier).font(GameUI.font(50, weight: .black))
            }
            .foregroundStyle(Art.color(vigor.level))
            .gameOutline(width: 2)
            if sleep != nil {
                HStack(spacing: 10) {
                    GameProgressBar(share: Double(vigor.score) / 100, color: Art.color(vigor.level), height: 20)
                    Text(verbatim: "\(vigor.score)")
                        .font(GameUI.font(22))
                        .foregroundStyle(.white)
                        .gameOutline()
                }
                .padding(.horizontal, 24)
                .padding(.top, 6)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("Vigor: \(vigor.level.name), \(multiplier) speed"))
        .accessibilityValue(sleep == nil ? Text(verbatim: "") : Text("Score \(vigor.score) out of 100"))
    }

    private var multiplier: String {
        vigor.level.multiplier.formatted(.number.precision(.fractionLength(0...2))) + "x"
    }

    // MARK: Sleep

    private func sleepCard(_ sleep: SleepSummary) -> some View {
        let isTracked = sleep.source == .health
        return HStack(spacing: 6) {
            sleepFact("moon.zzz.fill", GameUI.Palette.blue, duration(sleep.asleepSeconds),
                      isTracked ? Text("Time asleep") : Text("Time in bed"))
            sleepFact("bed.double.fill", GameUI.Palette.header, sleep.bedtime.formatted(date: .omitted, time: .shortened),
                      isTracked ? Text("Fell asleep") : Text("Went to bed"))
            sleepFact("sunrise.fill", .orange, sleep.wake.formatted(date: .omitted, time: .shortened),
                      Text("Woke up"))
        }
        .gamePanel()
    }

    private func sleepFact(_ symbol: String, _ color: Color, _ value: String, _ label: Text) -> some View {
        VStack(spacing: 4) {
            Image(systemName: symbol)
                .font(.system(size: 24, weight: .heavy))
                .foregroundStyle(color)
                .frame(height: 30)
            Text(verbatim: value)
                .font(GameUI.font(18))
                .lineLimit(1)
                .minimumScaleFactor(0.6)
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(label)
        .accessibilityValue(Text(verbatim: value))
    }

    /// To the nearest minute, such as "7h 40m".
    private func duration(_ seconds: TimeInterval) -> String {
        GameTime.short((seconds / 60).rounded() * 60)
    }

    // MARK: While you were away

    @ViewBuilder
    private var tallyTiles: some View {
        let tally = report.tally
        let honey = Int(tally.honeyRipened)
        let pollen = Int(tally.pollenEarned)
        let reserves = Int(tally.reservesUsed)
        LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 10) {
            if honey > 0 {
                ReportTile(value: "+\(GameUI.whole(tally.honeyRipened))", label: Text("Honey ripened")) {
                    ResourceIcon(resource: .honey, size: 34)
                }
            }
            if pollen > 0 {
                ReportTile(value: "+\(GameUI.whole(tally.pollenEarned))", label: Text("Pollen earned")) {
                    ResourceIcon(resource: .pollen, size: 34)
                }
            }
            if tally.beesHatched > 0 {
                ReportTile(value: "+\(tally.beesHatched)", label: Text("Bees hatched")) {
                    ResourceIcon(resource: .bees, size: 34)
                }
            }
            ColonyReportCard(colony: report.colony)
            // Only when the colony's news has no time gained to show.
            if report.nightShiftKept, (report.colony?.night?.extra ?? 0) < ColonyReportCard.leastExtra {
                ReportTile(value: NightShiftBadge.multiplier, label: Text("Night shift, builders' speed")) {
                    Image(systemName: "moon.stars.fill").foregroundStyle(GameUI.Palette.blue)
                }
            }
            if report.streak > 0 || tally.streakLost {
                ReportTile(value: "\(report.streak)", label: tally.streakLost ? Text("Streak ended. Current streak") : Text("Current streak")) {
                    Image(systemName: "flame.fill")
                        .foregroundStyle(tally.streakLost ? GameUI.Palette.gray : Color.orange)
                }
            }
            if reserves > 0 {
                ReportTile(value: "-\(GameUI.whole(tally.reservesUsed))", label: Text("Honey used to protect your streak"),
                           valueColor: GameUI.Palette.red) {
                    ResourceIcon(resource: .honey, size: 34)
                }
            }
        }
        if !tally.buildsFinished.isEmpty {
            HStack(spacing: 12) {
                Image(systemName: "hammer.fill")
                    .font(.system(size: 26, weight: .heavy))
                    .foregroundStyle(GameUI.Palette.header)
                    .accessibilityLabel(Text("Finished"))
                Text(verbatim: tally.buildsFinished.map(\.name).joined(separator: ", "))
                    .font(GameUI.font(16))
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
            }
            .gamePanel(padding: 12)
            .accessibilityElement(children: .combine)
        }
    }

    // MARK: The first day

    @ViewBuilder
    private var welcome: some View {
        JournalCard { SleepTargetRows() }
            .font(GameUI.font(16))
            .tint(GameUI.Palette.header)

        if HealthData.isAvailable {
            if healthAsked {
                JournalCard {
                    GameFactRow(symbol: "heart.fill", color: GameUI.Palette.red, title: Text("Apple Health"),
                                value: Text(Image(systemName: "checkmark")), spokenValue: Text("Set up"))
                }
            } else {
                connectHealth
            }
        }

        if permission == .authorized {
            JournalCard {
                GameFactRow(symbol: "bell.fill", color: GameUI.Palette.honey, title: Text("Notifications"),
                            value: Text(Image(systemName: "checkmark")), spokenValue: Text("On"))
            }
        } else if permission == .denied {
            JournalCard {
                GameFactRow(symbol: "bell.slash.fill", color: GameUI.Palette.gray, title: Text("Notifications"),
                            value: Text("Off"))
            }
        } else {
            Button {
                Task {
                    _ = await GameAlerts.requestPermission()
                    permission = await GameAlerts.status()
                }
            } label: {
                Label("Allow notifications", systemImage: "bell.fill")
            }
            .buttonStyle(ChunkyButtonStyle(color: GameUI.Palette.blue, isWide: true))
            .accessibilityHint(Text("At most three a day, and never after your bedtime."))
        }
    }

    private var connectHealth: some View {
        HealthConnectButton {
            if !report.isFirstDay { lateSleep = await HealthData.lastNight(now: Date()) }
            healthAsked = HealthData.hasAsked
        }
        .buttonStyle(ChunkyButtonStyle(color: GameUI.Palette.red, isWide: true))
    }
}

// MARK: - Pieces

/// Comes up into place once the comb is awake.
private struct Waking: ViewModifier {
    let awake: Bool

    func body(content: Content) -> some View {
        content.opacity(awake ? 1 : 0).offset(y: awake ? 0 : 12)
    }
}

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
                    .overlay { CombCell().stroke(GameUI.Palette.edge, lineWidth: 3) }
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

/// One result: a big symbol and its number, with a name under it if the symbol needs one.
struct ReportTile<Icon: View>: View {
    let value: String
    let label: Text
    let caption: String?
    let valueColor: Color
    let icon: Icon

    init(value: String, label: Text, caption: String? = nil, valueColor: Color = Art.ink, @ViewBuilder icon: () -> Icon) {
        self.value = value
        self.label = label
        self.caption = caption
        self.valueColor = valueColor
        self.icon = icon()
    }

    var body: some View {
        HStack(spacing: 10) {
            icon
                .font(.system(size: 28, weight: .heavy))
                .frame(width: 38, height: 38)
            VStack(alignment: .leading, spacing: 0) {
                Text(verbatim: value)
                    .font(GameUI.font(caption == nil ? 26 : 20))
                    .foregroundStyle(valueColor)
                if let caption {
                    Text(verbatim: caption).font(GameUI.font(13))
                }
            }
            .lineLimit(1)
            .minimumScaleFactor(0.5)
            Spacer(minLength: 0)
        }
        .gamePanel(padding: 12)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(label)
        .accessibilityValue(Text(verbatim: value))
    }
}
