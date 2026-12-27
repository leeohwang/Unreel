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
                .frame(maxWidth: 680)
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
        if let next = state.raidOutlook(now: Date()) { return Text("Wasps in \(WeekText.countdown(to: next.landsAt))") }
        return Text("Defence")
    }

    // MARK: How it went

    private func result(_ outcome: RaidOutcome) -> some View {
        HStack(alignment: .top, spacing: 12) {
            VStack(spacing: 12) {
                waspCount(outcome.wasps, size: 30)
                big("shield.lefthalf.filled", defenceTint(outcome.defence, against: outcome.wasps), outcome.defence, Text("Defence"))
                strength(outcome.defence, against: outcome.wasps)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .gamePanel()

            VStack(spacing: 12) {
                Image(systemName: outcome.drivenOff ? "checkmark.seal.fill" : "exclamationmark.shield.fill")
                    .font(.system(size: 48, weight: .black))
                    .foregroundStyle(outcome.drivenOff ? GameUI.Palette.green : GameUI.Palette.red)
                    .accessibilityHidden(true)
                if outcome.nectarLost > 0 { loss(outcome.nectarLost, size: 32) }
                if outcome.honeyWon > 0 { Amount(.honey, outcome.honeyWon, size: 32) }
                drivenOffTally
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .gamePanel()
        }
        // Two panels of one height.
        .fixedSize(horizontal: false, vertical: true)
    }

    // MARK: What is coming

    private func coming(_ state: GameState) -> some View {
        let defence = state.raidDefence
        let wasps = state.raidComing?.wasps ?? RaidBalance.wasps(chamberLevel: state.level(.queensChamber))
        let lost = state.raidLoss(wasps: wasps)
        return HStack(alignment: .top, spacing: 12) {
            VStack(spacing: 12) {
                waspCount(wasps, size: 48)
                drivenOffTally
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .gamePanel()

            VStack(spacing: 12) {
                HStack(spacing: 18) {
                    big("shield.lefthalf.filled", defenceTint(defence.total, against: wasps), defence.total, Text("Defence"))
                    if lost > 0 { loss(lost, size: 24) }
                }
                strength(defence.total, against: wasps)
                HStack(spacing: 8) {
                    part("shield.fill", Art.color(.guardPost), defence.posts, Text("Guard Posts"))
                    part(defence.guards, Text("Guards")) { BeePortrait(look: .guardBee, size: 34) }
                    part("rectangle.split.3x1.fill", Art.color(.wall), defence.walls, Text("Walls"))
                }
                if defence.idlePosts > 0 { idlePosts(defence.idlePosts) }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .gamePanel()
        }
        // Two panels of one height.
        .fixedSize(horizontal: false, vertical: true)
    }

    /// Guard Posts too far out: so many posts, and an arrow to the stores they should stand by.
    private func idlePosts(_ count: Int) -> some View {
        HStack(spacing: 6) {
            Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(GameUI.Palette.red)
            Text(verbatim: "\(count)").foregroundStyle(GameUI.Palette.red)
            Image(systemName: "shield.fill").foregroundStyle(Art.color(.guardPost))
            Image(systemName: "arrow.right")
            ResourceIcon(resource: .honey, size: 18)
            ResourceIcon(resource: .nectar, size: 18)
        }
        .font(GameUI.font(16))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("Move Guard Posts closer to your stores"))
        .accessibilityValue(Text(verbatim: "\(count)"))
    }

    // MARK: Parts

    private func defenceTint(_ defence: Int, against wasps: Int) -> Color {
        defence >= wasps ? GameUI.Palette.green : GameUI.Palette.honey
    }

    /// How much of the raid the defence holds off.
    private func strength(_ defence: Int, against wasps: Int) -> some View {
        GameProgressBar(share: Double(defence) / Double(max(wasps, 1)), color: defenceTint(defence, against: wasps), height: 16)
    }

    /// Raids driven off since the hive began.
    private var drivenOffTally: some View {
        let count = game.state.week?.raidsDrivenOff ?? 0
        return GameChip {
            Image(systemName: "checkmark.shield.fill").foregroundStyle(GameUI.Palette.green)
            Text(verbatim: "\(count)").monospacedDigit()
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("Raids driven off"))
        .accessibilityValue(Text(verbatim: "\(count)"))
    }

    /// "-12" and the nectar drop.
    private func loss(_ amount: Double, size: CGFloat) -> some View {
        HStack(spacing: 1) {
            Text(verbatim: "-").font(GameUI.font(size))
            Amount(.nectar, amount, isGain: false, size: size)
        }
        .foregroundStyle(GameUI.Palette.red)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: "-\(GameUI.whole(amount)) \(Art.Resource.nectar.name)"))
    }

    private func big(_ symbol: String, _ tint: Color, _ value: Int, _ label: Text, size: CGFloat = 30) -> some View {
        HStack(spacing: 6) {
            Image(systemName: symbol).foregroundStyle(tint)
            Text(verbatim: "\(value)").monospacedDigit()
        }
        .font(GameUI.font(size))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(label)
        .accessibilityValue(Text(verbatim: "\(value)"))
    }

    private func waspCount(_ count: Int, size: CGFloat) -> some View {
        HStack(spacing: 6) {
            Image("wasp").resizable().scaledToFit().frame(width: size * 2, height: size * 2)
            Text(verbatim: "\(count)").monospacedDigit()
        }
        .font(GameUI.font(size))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("Wasps"))
        .accessibilityValue(Text(verbatim: "\(count)"))
    }

    private func part(_ symbol: String, _ tint: Color, _ value: Int, _ label: Text) -> some View {
        part(value, label) {
            Image(systemName: symbol).font(.system(size: 20, weight: .black)).foregroundStyle(tint)
        }
    }

    private func part<Icon: View>(_ value: Int, _ label: Text, @ViewBuilder icon: () -> Icon) -> some View {
        HStack(spacing: 8) {
            icon()
                // Symbols differ in height; the three panels should not.
                .frame(height: 24)
                .accessibilityHidden(true)
            Text(verbatim: "+\(value)").font(GameUI.font(20)).monospacedDigit()
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 8)
        .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(GameUI.Palette.tile))
        .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(GameUI.Palette.edge, lineWidth: 2))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(label)
        .accessibilityValue(Text(verbatim: "\(value)"))
    }
}
