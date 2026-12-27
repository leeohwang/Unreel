import SwiftUI

/// What the player is saving for, over the Build button: the chamber's picture, the level it
/// would reach, and how much of the price is in the stores. Green once it can be started.
struct NextGoalCard: View {
    @EnvironmentObject private var game: GameStore
    @ObservedObject private var guide = HiveGuide.shared

    var body: some View {
        if let goal = game.state.nextGoal {
            Button { open(goal) } label: { card(goal) }
                .buttonStyle(GameRowStyle())
                .accessibilityElement(children: .ignore)
                .accessibilityAddTraits(.isButton)
                .accessibilityLabel(Text("Next: \(goal.kind.name) level \(goal.toLevel)"))
                .accessibilityValue(Text("\(HiveFormat.whole(min(game.state.honey, goal.honey))) of \(HiveFormat.whole(goal.honey)) honey"))
        }
    }

    private func card(_ goal: NextGoal) -> some View {
        HStack(spacing: 6) {
            StructureIcon(kind: goal.kind, level: goal.toLevel)
                .frame(width: 40, height: 42)
                .overlay(alignment: .bottomTrailing) { HiveLevelBadge(level: goal.toLevel, size: 20).offset(x: 4, y: 3) }
            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 3) {
                    ResourceIcon(resource: .honey, size: 14)
                    Text(verbatim: "\(HiveFormat.whole(min(game.state.honey, goal.honey)))/\(HiveFormat.whole(goal.honey))")
                        .font(GameUI.font(12)).foregroundStyle(.white).gameOutline()
                        .lineLimit(1).minimumScaleFactor(0.6)
                }
                GameProgressBar(share: goal.share, color: goal.isReady ? GameUI.Palette.green : GameUI.Palette.honey, height: 12)
            }
        }
        .padding(.leading, 6)
        .padding(.trailing, 8)
        .padding(.vertical, 5)
        .frame(width: 142)
        .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(GameUI.Palette.track))
        .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous)
            .strokeBorder(goal.isReady ? GameUI.Palette.green : GameUI.Palette.edge, lineWidth: goal.isReady ? 2.5 : 2))
        .contentShape(Rectangle())
    }

    /// To where it is done: the chamber's own page, or straight to placing a new one.
    private func open(_ goal: NextGoal) {
        if let id = goal.structureID {
            guide.openSheet = .structure(id)
        } else if game.state.placeBlock(goal.kind) == nil {
            guide.startPlacing(goal.kind)
        } else {
            guide.openBuildList()
        }
    }
}
