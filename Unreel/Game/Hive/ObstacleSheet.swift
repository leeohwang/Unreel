import SwiftUI

/// A twig, a leaf, a rock: what it costs to have it cleared away, and what it pays.
/// A ruin: what it costs to repair, and the chamber it turns into.
struct ObstacleSheet: View {
    @EnvironmentObject private var game: GameStore
    @ObservedObject private var guide = HiveGuide.shared
    @Environment(\.dismiss) private var dismiss
    let obstacleID: UUID

    private var obstacle: Obstacle? { (game.state.obstacles ?? []).first { $0.id == obstacleID } }

    var body: some View {
        VStack(spacing: 0) {
            GameHeader(title: Text(verbatim: obstacle.map { HiveText.obstacle($0.look) } ?? "")) { dismiss() }
            ScrollView {
                if let obstacle {
                    Group {
                        if let kind = obstacle.ruin { repair(obstacle, kind) } else { details(obstacle) }
                    }
                        .frame(maxWidth: 460)
                        .padding(16)
                        .frame(maxWidth: .infinity)
                }
            }
        }
        .background(GameUI.Palette.panel.ignoresSafeArea())
        // It has been cleared while the sheet was open.
        .onChange(of: obstacle == nil) { _, isGone in if isGone { dismiss() } }
    }

    /// Before, after, and the price.
    @ViewBuilder
    private func repair(_ obstacle: Obstacle, _ kind: StructureKind) -> some View {
        let block = game.state.repairBlock(obstacle.id)
        let price = Balance.repair(kind)
        VStack(spacing: 14) {
            HStack(spacing: 14) {
                Image(uiImage: HiveTextures.obstaclePicture(obstacle.look))
                    .resizable()
                    .scaledToFit()
                    .frame(width: 88, height: 80)
                Image(systemName: "arrow.right")
                    .font(.system(size: 20, weight: .black))
                    .foregroundStyle(GameUI.Palette.header)
                StructureIcon(kind: kind, level: 1)
                    .frame(width: 88, height: 80)
                Spacer(minLength: 0)
                if let block { HiveBlockBadge(block: block, kind: kind) }
            }
            .accessibilityHidden(block == nil)
            .frame(maxWidth: .infinity, alignment: .leading)
            .gamePanel()
            HiveBigButton(title: Text("Repair"), honey: price.honey, seconds: price.seconds,
                          isShort: HiveText.isShortOfHoney(block),
                          isOn: block == nil && guide.allows(.clear(obstacle.id))) {
                // The ruin is gone from the list now, which closes the sheet.
                guard game.repair(obstacle) == nil else { return }
                guide.events.send(.clearingStarted(obstacle.id))
            }
            .accessibilityLabel(Text("Repair the \(kind.name)"))
            .accessibilityHint(Text(verbatim: block.map { HiveText.explanation($0, for: kind) } ?? ""))
        }
    }

    @ViewBuilder
    private func details(_ obstacle: Obstacle) -> some View {
        let clearing = (game.state.clears ?? []).first { $0.obstacleID == obstacle.id }
        let block = game.state.clearBlock(obstacle.id)
        let price = Balance.clearing(obstacle.look)
        VStack(spacing: 14) {
            HStack(spacing: 14) {
                Image(uiImage: HiveTextures.obstaclePicture(obstacle.look))
                    .resizable()
                    .scaledToFit()
                    .frame(width: 72, height: 72)
                    .accessibilityHidden(true)
                if let clearing {
                    Image(systemName: "hammer.fill")
                        .font(.system(size: 20, weight: .black))
                        .foregroundStyle(GameUI.Palette.header)
                        .accessibilityHidden(true)
                    GameProgressBar(share: 1 - clearing.remainingWork / max(clearing.totalWork, 1), height: 22)
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel(Text("Clearing progress"))
                        .accessibilityValue(Text(verbatim: percent(clearing)))
                } else {
                    Amount(.pollen, Balance.clearing(obstacle.look).pollen, size: 24)
                    Spacer(minLength: 0)
                    if let block { HiveBlockBadge(block: block, kind: nil) }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .gamePanel()
            if clearing == nil {
                HiveBigButton(title: Text("Clear"), honey: price.honey, seconds: price.seconds,
                              isShort: HiveText.isShortOfHoney(block),
                              isOn: block == nil && guide.allows(.clear(obstacle.id))) {
                    guard game.clear(obstacle) == nil else { return }
                    guide.events.send(.clearingStarted(obstacle.id))
                    dismiss()
                }
                .accessibilityLabel(Text(verbatim: HiveText.clearTitle(obstacle.look)))
                .accessibilityHint(Text(verbatim: block.map { HiveText.explanation($0, for: nil) } ?? ""))
                .hiveSpotlight(guide.isSpotlit(.clear(obstacle.id)))
            }
        }
    }

    private func percent(_ clearing: Clearing) -> String {
        let share = min(max(1 - clearing.remainingWork / max(clearing.totalWork, 1), 0), 1)
        return share.formatted(.percent.precision(.fractionLength(0)))
    }
}

/// The main button of a sheet: a word on the left, its price and time on the right.
struct HiveBigButton: View {
    let title: Text
    let honey: Double
    let seconds: TimeInterval
    /// There is not enough honey: the price turns red.
    let isShort: Bool
    let isOn: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 10) {
                title
                Spacer(minLength: 0)
                HiveCost(honey: honey, seconds: seconds, isShort: isShort, size: 19)
            }
        }
        .buttonStyle(ChunkyButtonStyle(color: GameUI.Palette.green, size: .large, isWide: true))
        .disabled(!isOn)
        .accessibilityValue(Text("\(HiveFormat.whole(honey)) honey, \(HiveFormat.duration(seconds))"))
    }
}
