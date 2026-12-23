import SwiftUI

/// The weekly goal: three sizes to pick from, then its progress.
struct GoalSheet: View {
    @EnvironmentObject private var game: GameStore

    var body: some View {
        let now = Date()
        let state = game.state
        VStack(spacing: 16) {
            if let goal = state.week?.goal {
                progress(goal, done: state.goalProgress(now: now))
            } else {
                let offers = state.goalOffers(now: now)
                Text(offers.first?.kind.title ?? "")
                    .font(.title3.weight(.bold))
                HStack(spacing: 10) {
                    ForEach(offers) { offer in offerButton(offer) }
                }
            }
        }
        .padding(20)
        .frame(maxWidth: 560)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func offerButton(_ offer: GoalOffer) -> some View {
        Button { game.pickGoal(offer.size) } label: {
            VStack(spacing: 6) {
                Text(offer.size.name).font(.subheadline.weight(.heavy))
                Text(verbatim: offer.kind.amount(offer.target)).font(.footnote.weight(.semibold))
                JellyAmount(count: offer.jelly)
            }
            .foregroundStyle(Art.ink)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 14)
            .background(Art.Resource.honey.color, in: RoundedRectangle(cornerRadius: 14))
            .overlay(RoundedRectangle(cornerRadius: 14).stroke(.white.opacity(0.85), lineWidth: 2))
            .opacity(offer.reachable ? 1 : 0.4)
        }
        .buttonStyle(.plain)
        .disabled(!offer.reachable)
        .accessibilityLabel(Text("\(offer.size.name): \(offer.kind.amount(offer.target)), pays \(offer.jelly) royal jelly"))
    }

    private func progress(_ goal: WeeklyGoal, done: Int) -> some View {
        VStack(spacing: 14) {
            Text(goal.kind.title).font(.title3.weight(.bold))
            ProgressView(value: Double(done), total: Double(max(goal.target, 1)))
                .tint(Art.Resource.royalJelly.color)
                .scaleEffect(y: 2.2)
                .padding(.horizontal, 8)
            HStack(spacing: 14) {
                Text(verbatim: "\(done)/\(goal.target)").font(.headline.monospacedDigit())
                JellyAmount(count: goal.jelly)
                if goal.isMet {
                    Image(systemName: "checkmark.seal.fill")
                        .foregroundStyle(.green)
                        .accessibilityLabel(Text("Goal met"))
                }
            }
        }
    }
}

/// "+2" beside the royal jelly symbol.
struct JellyAmount: View {
    let count: Int

    var body: some View {
        HStack(spacing: 3) {
            Text(verbatim: "+\(count)").font(.subheadline.weight(.bold).monospacedDigit())
            ResourceIcon(resource: .royalJelly, size: 15)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("\(count) royal jelly"))
    }
}
