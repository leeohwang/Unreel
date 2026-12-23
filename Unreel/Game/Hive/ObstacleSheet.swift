import SwiftUI

/// A twig, pebble or leaf: what it costs to have it cleared away.
struct ObstacleSheet: View {
    @EnvironmentObject private var game: GameStore
    @ObservedObject private var guide = HiveGuide.shared
    @Environment(\.dismiss) private var dismiss
    let obstacleID: UUID

    private var obstacle: Obstacle? { (game.state.obstacles ?? []).first { $0.id == obstacleID } }

    var body: some View {
        ScrollView {
            if let obstacle {
                details(obstacle)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(20)
                    .padding(.top, 8)
            }
        }
        // It has been cleared while the sheet was open.
        .onChange(of: obstacle == nil) { _, isGone in if isGone { dismiss() } }
    }

    @ViewBuilder
    private func details(_ obstacle: Obstacle) -> some View {
        let clearing = (game.state.clears ?? []).first { $0.obstacleID == obstacle.id }
        let block = game.state.clearBlock(obstacle.id)
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 14) {
                Image(uiImage: HiveTextures.obstaclePicture(obstacle.look))
                    .resizable()
                    .scaledToFit()
                    .frame(width: 60, height: 60)
                    .accessibilityHidden(true)
                Text(verbatim: HiveText.obstacle(obstacle.look)).font(.title2.bold())
            }
            if let clearing {
                Text("Builders are clearing it away.").font(.headline)
                ProgressView(value: min(max(1 - clearing.remainingWork / max(clearing.totalWork, 1), 0), 1))
                    .tint(Art.Resource.honey.color)
                    .accessibilityLabel(Text("Clearing progress"))
            } else {
                Text("Builders can clear it away to make room. You get up to \(HiveFormat.whole(Balance.clearPollen)) pollen for it.")
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                HiveCost(honey: Balance.clearHoney, seconds: Balance.clearSeconds)
                if let block {
                    Text(verbatim: HiveText.reason(block, for: nil))
                        .font(.footnote)
                        .fixedSize(horizontal: false, vertical: true)
                }
                HiveBigButton(title: Text(verbatim: HiveText.clearTitle(obstacle.look)),
                              isOn: block == nil && guide.allows(.clear(obstacle.id))) {
                    guard game.clear(obstacle) == nil else { return }
                    guide.events.send(.clearingStarted(obstacle.id))
                    dismiss()
                }
                .hiveSpotlight(guide.isSpotlit(.clear(obstacle.id)))
            }
        }
    }
}

/// The main button of a sheet.
struct HiveBigButton: View {
    let title: Text
    let isOn: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            title
                .font(.headline)
                .foregroundStyle(isOn ? Art.ink : Color.secondary)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 6)
        }
        .buttonStyle(.borderedProminent)
        .tint(Art.Resource.honey.color)
        .disabled(!isOn)
    }
}
