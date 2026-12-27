import SwiftUI

/// The button on the hive screen that opens the bloom season, with how many rewards wait there.
struct SeasonButton: View {
    @EnvironmentObject private var game: GameStore
    @State private var isOpen = false

    var body: some View {
        if game.state.seasonOpen, let progress = game.seasonProgress {
            let count: Int = progress.claimable.count
            TileButton(title: nil, color: GameUI.Palette.tile, side: 46, action: {
                HiveGuide.shared.sawSeason(claims: count)
                isOpen = true
            }) {
                BloomIcon(bloom: progress.bloom, size: 32)
            }
            .accessibilityLabel(Text("\(progress.bloom.name) season"))
            .accessibilityValue(count > 0 ? Text("\(count) to claim") : Text(verbatim: ""))
            .accessibilityIdentifier("season-button")
            .hiveFrame(.seasonButton)
            .overlay(alignment: .topTrailing) {
                if count > 0 {
                    CountBadge(count: count)
                        .offset(x: 6, y: -6)
                        .allowsHitTesting(false)
                        .accessibilityHidden(true)
                }
            }
            .sheet(isPresented: $isOpen) { SeasonScreen().huneeExplains(.season) }
        }
    }
}

/// While nectar flows: how much more a trip brings home, and for how long.
struct NectarFlowChip: View {
    @EnvironmentObject private var game: GameStore

    var body: some View {
        if let flow = game.nectarFlow {
            let times: String = HiveFormat.number(1 + flow.bonus)
            let left: String = GameTime.short(flow.until.timeIntervalSinceNow)
            GameChip {
                ResourceIcon(resource: .nectar, size: 16)
                Text(verbatim: "x\(times)")
                Text(verbatim: left).monospacedDigit()
            }
            .lineLimit(1)
            .fixedSize()
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text("Nectar flow: \(times) times the nectar for \(left)"))
        }
    }
}

extension HiveToast {
    /// A new step of the season's track.
    static func season(_ progress: SeasonProgress) -> HiveToast {
        HiveToast(symbol: "camera.macro", text: "\(progress.steps)/\(Balance.seasonSteps)",
                  spoken: String(localized: "\(progress.bloom.name) season: step \(progress.steps) of \(Balance.seasonSteps) reached."))
    }
}
