import SwiftUI

/// The weekly goal: three sizes to pick from, then its progress.
struct GoalSheet: View {
    @EnvironmentObject private var game: GameStore
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        let now = Date()
        let state = game.state
        let kind = state.week?.goal?.kind ?? GameState.goalKind(inWeekOf: now)
        VStack(spacing: 0) {
            GameHeader(title: Text(kind.title)) { dismiss() }
            ScrollView {
                Group {
                    if let goal = state.week?.goal {
                        progress(goal, done: state.goalProgress(now: now))
                    } else {
                        HStack(alignment: .top, spacing: 10) {
                            ForEach(state.goalOffers(now: now)) { offer in offerButton(offer) }
                        }
                    }
                }
                .padding(16)
                .frame(maxWidth: 620)
                .frame(maxWidth: .infinity)
            }
        }
        .background(GameUI.Palette.panel.ignoresSafeArea())
    }

    private func offerButton(_ offer: GoalOffer) -> some View {
        VStack(spacing: 8) {
            Text(verbatim: offer.kind.amount(offer.target)).font(GameUI.font(17))
            Amount(.royalJelly, Double(offer.jelly), size: 20)
            Button { game.pickGoal(offer.size) } label: { Text(offer.size.name) }
                .buttonStyle(ChunkyButtonStyle(color: color(offer.size), size: .small, isWide: true))
                .disabled(!offer.reachable)
        }
        .frame(maxWidth: .infinity)
        .gamePanel(padding: 10)
        .opacity(offer.reachable ? 1 : 0.55)
        .accessibilityElement(children: .combine)
    }

    private func color(_ size: GoalSize) -> Color {
        switch size {
        case .small: return GameUI.Palette.green
        case .medium: return GameUI.Palette.blue
        case .large: return GameUI.Palette.honey
        }
    }

    private func progress(_ goal: WeeklyGoal, done: Int) -> some View {
        HStack(spacing: 14) {
            Image(systemName: goal.isMet ? "checkmark.seal.fill" : "target")
                .font(.system(size: 26, weight: .black))
                .foregroundStyle(goal.isMet ? GameUI.Palette.green : GameUI.Palette.header)
                .accessibilityLabel(goal.isMet ? Text("Goal met") : Text("Weekly goal"))
            GameProgressBar(share: Double(done) / Double(max(goal.target, 1)), color: Art.Resource.royalJelly.color, height: 22)
            Text(verbatim: "\(done)/\(goal.target)").font(GameUI.font(20)).monospacedDigit()
            Amount(.royalJelly, Double(goal.jelly), size: 20)
        }
        .gamePanel()
    }
}
