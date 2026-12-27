import SwiftUI

/// The week on the hive screen: a chip for the weekly goal and one for the wasps,
/// the sheets they open, and the raid itself when one has landed.
///
/// It keeps its own state, so the hive screen only has to place it.
struct WeekOverlay: View {
    @EnvironmentObject private var game: GameStore
    @ObservedObject private var guide = HiveGuide.shared
    /// Whether the hive is in front with nothing over it.
    let canShow: Bool

    private enum Sheet: String, Identifiable {
        case goal, raid, outcome
        var id: String { rawValue }
    }

    @State private var sheet: Sheet?
    @State private var playing = false

    var body: some View {
        let state = game.state
        HStack(spacing: 6) {
            if state.introDone {
                // In a hive's first week each arrives on its own day.
                if state.unlocked(.weeklyGoal) { goalChip.firstWeekSpotlight(.weeklyGoal, below: true).explores(.goal) }
                if state.unlocked(.raids) {
                    raidChip.firstWeekSpotlight(.raids, below: true)
                } else {
                    lockedRaidChip
                }
            }
        }
        .fixedSize()
        .dynamicTypeSize(...DynamicTypeSize.xxLarge)
        .onChange(of: canShow, initial: true) { _, _ in showNews() }
        .onChange(of: state.raidToShow?.id) { _, _ in showNews() }
        .onChange(of: state.week?.goal?.metAt) { _, _ in showNews() }
        // The morning report and the welcome back need the screen to themselves.
        .onChange(of: game.hasNews) { _, hasNews in if hasNews { sheet = nil } }
        .sheet(item: $sheet, onDismiss: showNews) { which in
            Group {
                switch which {
                case .goal: GoalSheet().huneeExplains(.goal)
                case .raid: RaidSheet(outcome: nil)
                case .outcome: RaidSheet(outcome: state.week?.lastRaid)
                }
            }
            .environmentObject(game)
            .presentationDetents([.medium, .large])
        }
    }

    private var goalChip: some View {
        let state = game.state
        return Button { sheet = .goal } label: {
            WeekChip(symbol: state.week?.goal?.isMet == true ? "checkmark.seal.fill" : "target", tint: Art.Resource.royalJelly.color) {
                if let goal = state.week?.goal {
                    Text(verbatim: "\(state.goalProgress(now: Date()))/\(goal.target)")
                } else {
                    Text("Goal")
                }
            }
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text("Weekly goal"))
    }

    /// The hive's defence against the next wasps, all week long: red while it falls short of
    /// wasps that are on their way.
    private var raidChip: some View {
        let state = game.state
        let outlook = state.raidOutlook(now: Date())
        let wasps = outlook?.wasps ?? RaidBalance.wasps(chamberLevel: state.level(.queensChamber))
        let defence = state.raidDefence.total
        let isSighted = outlook?.isSighted == true
        let color: Color = defence >= wasps ? GameUI.Palette.green : isSighted ? Color(red: 1, green: 0.48, blue: 0.42) : GameUI.Palette.honey
        let time: String? = outlook.map { WeekText.countdown(to: $0.landsAt) }
        return Button { sheet = .raid } label: {
            GameChip {
                waspPicture
                Image(systemName: "shield.lefthalf.filled").foregroundStyle(color)
                Text(verbatim: "\(defence)/\(wasps)").foregroundStyle(color).monospacedDigit()
                if let time { Text(verbatim: time).monospacedDigit() }
            }
            .lineLimit(1)
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(time.map { Text("\(wasps) wasps land in \($0)") } ?? Text("Defence"))
        .accessibilityValue(Text("Defence \(defence) of \(wasps)"))
    }

    /// Before the first week comes to the wasps: that they will come, and on which day.
    private var lockedRaidChip: some View {
        let day = FirstWeekDay.unlocking(.raids).rawValue
        return Button { guide.notice = String(localized: "Wasps: day \(day)") } label: {
            GameChip {
                waspPicture.saturation(0)
                Image(systemName: "lock.fill")
                Text("Day \(day)")
            }
            .lineLimit(1)
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text("Wasps come on day \(day)"))
    }

    private var waspPicture: some View {
        Image("wasp").resizable().scaledToFit().frame(width: 22, height: 22).padding(.vertical, -3)
    }

    /// Plays a raid that landed while the player was away, then shows how it went.
    /// After that, a goal that was met.
    private func showNews() {
        guard canShow, sheet == nil, !playing else { return }
        if let outcome = game.state.raidToShow {
            playing = true
            guide.focusOnRaid()
            guide.playRaid(wasps: outcome.wasps) {
                playing = false
                game.markRaidSeen()
                sheet = .outcome
            }
        } else if let goal = game.state.week?.goal, goal.isMet, !goal.metSeen {
            game.markGoalSeen()
            sheet = .goal
        }
    }
}

/// A small tappable chip over the hive, in the shared game style.
struct WeekChip<Content: View>: View {
    let symbol: String
    let tint: Color
    @ViewBuilder var content: Content

    var body: some View {
        GameChip {
            Image(systemName: symbol).foregroundStyle(tint)
            content.monospacedDigit()
        }
        .lineLimit(1)
        .contentShape(Capsule())
    }
}

enum WeekText {
    /// "2d 4h", "3h 12m" or "0:45".
    static func countdown(to date: Date, now: Date = Date()) -> String {
        let s = Int(max(0, date.timeIntervalSince(now)))
        if s >= 86400 { return "\(s / 86400)d \(s % 86400 / 3600)h" }
        if s >= 3600 { return "\(s / 3600)h \(s % 3600 / 60)m" }
        return String(format: "%d:%02d", s / 60, s % 60)
    }
}
