import SwiftUI

/// The wasps against the hive's defence: before a raid (what is coming and what stands
/// against it) or after one (`outcome`: how it went).
struct RaidSheet: View {
    @EnvironmentObject private var game: GameStore
    @Environment(\.dismiss) private var dismiss
    let outcome: RaidOutcome?

    var body: some View {
        let state = game.state
        VStack(spacing: 0) {
            GameHeader(title: title(state)) { dismiss() }
            ScrollView {
                Group {
                    if let outcome {
                        result(outcome)
                    } else {
                        coming(state)
                    }
                }
                .padding(16)
                .frame(maxWidth: 620)
                .frame(maxWidth: .infinity)
            }
        }
        .background(GameUI.Palette.panel.ignoresSafeArea())
        // Once the wasps land there is nothing left to prepare for: make way for the raid.
        .onChange(of: state.raidComing == nil) { _, landed in
            if landed, outcome == nil { dismiss() }
        }
    }

    private func title(_ state: GameState) -> Text {
        if let outcome { return outcome.drivenOff ? Text("Wasps driven off") : Text("Wasps got through") }
        if let raid = state.raidComing { return Text("Wasps in \(WeekText.countdown(to: raid.landsAt))") }
        return Text("Defence")
    }

    private func result(_ outcome: RaidOutcome) -> some View {
        HStack(spacing: 18) {
            versus(wasps: outcome.wasps, defence: outcome.defence)
            Spacer(minLength: 0)
            if outcome.nectarLost > 0 { loss(outcome.nectarLost) }
            if outcome.honeyWon > 0 { Amount(.honey, outcome.honeyWon, size: 24) }
        }
        .gamePanel()
    }

    @ViewBuilder
    private func coming(_ state: GameState) -> some View {
        let defence = state.raidDefence
        let wasps = state.raidComing?.wasps ?? RaidBalance.wasps(chamberLevel: state.level(.queensChamber))
        let lost = state.raidLoss(wasps: wasps)
        VStack(spacing: 10) {
            HStack(spacing: 18) {
                versus(wasps: wasps, defence: defence.total)
                Spacer(minLength: 0)
                if lost > 0 { loss(lost) }
            }
            .gamePanel()
            HStack(spacing: 10) {
                part("shield.fill", Art.color(.guardPost), defence.posts, Text("Guard Posts"))
                part("figure.fencing", Art.Resource.bees.color, defence.guards, Text("Guards"))
                part("rectangle.split.3x1.fill", Art.color(.wall), defence.walls, Text("Walls"))
            }
            if defence.idlePosts > 0 {
                Label("Move Guard Posts closer to your stores", systemImage: "exclamationmark.triangle.fill")
                    .font(GameUI.font(14))
                    .foregroundStyle(GameUI.Palette.red)
            }
        }
    }

    /// "-12" and the nectar drop.
    private func loss(_ amount: Double) -> some View {
        HStack(spacing: 4) {
            Text(verbatim: "-\(GameUI.whole(amount))").font(GameUI.font(24)).foregroundStyle(GameUI.Palette.red)
            ResourceIcon(resource: .nectar, size: 26)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: "-\(GameUI.whole(amount)) \(Art.Resource.nectar.name)"))
    }

    private func versus(wasps: Int, defence: Int) -> some View {
        HStack(spacing: 16) {
            big("ant.fill", GameUI.Palette.red, wasps, Text("Wasps"))
            Text(verbatim: "vs").font(GameUI.font(16)).opacity(0.6).accessibilityHidden(true)
            big("shield.lefthalf.filled", defence >= wasps ? GameUI.Palette.green : GameUI.Palette.honey, defence, Text("Defence"))
        }
    }

    private func big(_ symbol: String, _ tint: Color, _ value: Int, _ label: Text) -> some View {
        HStack(spacing: 6) {
            Image(systemName: symbol).foregroundStyle(tint)
            Text(verbatim: "\(value)").monospacedDigit()
        }
        .font(GameUI.font(30))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(label)
        .accessibilityValue(Text(verbatim: "\(value)"))
    }

    private func part(_ symbol: String, _ tint: Color, _ value: Int, _ label: Text) -> some View {
        HStack(spacing: 8) {
            Image(systemName: symbol).font(.system(size: 20, weight: .black)).foregroundStyle(tint)
                // Symbols differ in height; the three panels should not.
                .frame(height: 24)
                .accessibilityHidden(true)
            Text(verbatim: "+\(value)").font(GameUI.font(20)).monospacedDigit()
        }
        .frame(maxWidth: .infinity)
        .gamePanel(padding: 10)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(label)
        .accessibilityValue(Text(verbatim: "\(value)"))
    }
}
