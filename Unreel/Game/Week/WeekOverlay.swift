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
                goalChip
                if let raid = state.raidComing { raidChip(raid) }
            }
            Spacer(minLength: 0)
        }
        .dynamicTypeSize(...DynamicTypeSize.xxLarge)
        .onChange(of: canShow, initial: true) { _, _ in showNews() }
        .onChange(of: state.raidToShow?.id) { _, _ in showNews() }
        .onChange(of: state.week?.goal?.metAt) { _, _ in showNews() }
        .sheet(item: $sheet, onDismiss: showNews) { which in
            Group {
                switch which {
                case .goal: GoalSheet()
                case .raid: RaidSheet(outcome: nil)
                case .outcome: RaidSheet(outcome: state.week?.lastRaid)
                }
            }
            .environmentObject(game)
            .presentationDetents([.medium, .large])
            .presentationDragIndicator(.visible)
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

    private func raidChip(_ raid: WaspRaid) -> some View {
        Button { sheet = .raid } label: {
            WeekChip(symbol: "exclamationmark.shield.fill", tint: Art.color(.guardPost)) {
                Text(verbatim: "\(raid.wasps) · \(WeekText.countdown(to: raid.landsAt))")
            }
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text("\(raid.wasps) wasps land in \(WeekText.countdown(to: raid.landsAt))"))
    }

    /// Plays a raid that landed while the player was away, then shows how it went.
    /// After that, a goal that was met.
    private func showNews() {
        guard canShow, sheet == nil, !playing else { return }
        if let outcome = game.state.raidToShow {
            playing = true
            guide.focus(on: .zero)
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

/// A small tappable chip over the hive.
struct WeekChip<Content: View>: View {
    let symbol: String
    let tint: Color
    @ViewBuilder var content: Content

    var body: some View {
        HStack(spacing: 4) {
            Image(systemName: symbol).foregroundStyle(tint)
            content
        }
        .font(.caption.weight(.semibold).monospacedDigit())
        .lineLimit(1)
        .padding(.horizontal, 9)
        .padding(.vertical, 6)
        .background(.regularMaterial, in: Capsule())
        .overlay(Capsule().strokeBorder(tint.opacity(0.6), lineWidth: 1))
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
