import SwiftUI

/// The wasps against the hive's defence: before a raid (what is coming and what stands
/// against it) or after one (`outcome`: how it went).
struct RaidSheet: View {
    @EnvironmentObject private var game: GameStore
    let outcome: RaidOutcome?

    var body: some View {
        let state = game.state
        let defence = state.raidDefence
        VStack(spacing: 16) {
            if let outcome {
                Text(outcome.drivenOff ? "Wasps driven off" : "Some wasps got through")
                    .font(.title3.weight(.bold))
                versus(wasps: outcome.wasps, defence: outcome.defence)
                HStack(spacing: 18) {
                    if outcome.nectarLost > 0 { amount("-\(HiveFormat.whole(outcome.nectarLost))", .nectar) }
                    if outcome.honeyWon > 0 { amount("+\(HiveFormat.whole(outcome.honeyWon))", .honey) }
                }
            } else if let raid = state.raidComing {
                Text(verbatim: WeekText.countdown(to: raid.landsAt))
                    .font(.title2.weight(.heavy).monospacedDigit())
                    .accessibilityLabel(Text("Wasps land in \(WeekText.countdown(to: raid.landsAt))"))
                versus(wasps: raid.wasps, defence: defence.total)
                let loss = state.raidLoss(wasps: raid.wasps)
                if loss > 0 { amount("-\(HiveFormat.whole(loss))", .nectar) }
            }
            if outcome == nil {
                HStack(spacing: 10) {
                    part("shield.fill", Art.color(.guardPost), defence.posts, Text("Guard Posts"))
                    part("figure.fencing", Art.Resource.bees.color, defence.guards, Text("Guards"))
                    part("rectangle.split.3x1.fill", Art.color(.wall), defence.walls, Text("Walls by the stores"))
                }
                if defence.idlePosts > 0 {
                    Label("A Guard Post is too far from your stores", systemImage: "exclamationmark.triangle.fill")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(.orange)
                }
            }
        }
        .padding(20)
        .frame(maxWidth: 560)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func versus(wasps: Int, defence: Int) -> some View {
        HStack(spacing: 22) {
            big("ant.fill", Art.color(.guardPost), wasps, Text("Wasps"))
            Text(verbatim: "vs").font(.headline).foregroundStyle(.secondary).accessibilityHidden(true)
            big("shield.lefthalf.filled", defence >= wasps ? .green : .orange, defence, Text("Defence"))
        }
    }

    private func big(_ symbol: String, _ tint: Color, _ value: Int, _ label: Text) -> some View {
        HStack(spacing: 6) {
            Image(systemName: symbol).foregroundStyle(tint)
            Text(verbatim: "\(value)").monospacedDigit()
        }
        .font(.system(size: 30, weight: .heavy))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(label)
        .accessibilityValue(Text(verbatim: "\(value)"))
    }

    private func part(_ symbol: String, _ tint: Color, _ value: Int, _ label: Text) -> some View {
        VStack(spacing: 4) {
            Image(systemName: symbol).font(.title3).foregroundStyle(tint)
            Text(verbatim: "\(value)").font(.headline.monospacedDigit())
            label.font(.caption2.weight(.semibold)).foregroundStyle(.secondary).multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 10)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 12))
        .accessibilityElement(children: .combine)
    }

    private func amount(_ text: String, _ resource: Art.Resource) -> some View {
        HStack(spacing: 4) {
            Text(verbatim: text).font(.title3.weight(.bold).monospacedDigit())
            ResourceIcon(resource: resource, size: 20)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: "\(text) \(resource.name)"))
    }
}
