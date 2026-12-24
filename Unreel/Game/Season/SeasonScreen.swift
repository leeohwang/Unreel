import SwiftUI
import UIKit

/// The bloom season: the petals toward the next step, the track of 30 steps with their
/// rewards, and under it the emblems and the seasons gone by.
struct SeasonScreen: View {
    @EnvironmentObject private var game: GameStore
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// The step whose tile is popping after its reward was taken.
    @State private var popped: Int?

    init() {}

    var body: some View {
        let progress: SeasonProgress? = game.seasonProgress
        VStack(spacing: 0) {
            if let progress {
                GameHeader(title: Text(verbatim: progress.bloom.name)) { dismiss() }
                    .overlay(alignment: .leading) { badge(progress).padding(.leading, 12) }
                ScrollView {
                    VStack(spacing: 12) {
                        petals(progress).padding(.horizontal, 16)
                        track(progress)
                        collection
                    }
                    .padding(.vertical, 12)
                }
            } else {
                GameHeader(title: Text("Season")) { dismiss() }
                Spacer(minLength: 0)
            }
        }
        .foregroundStyle(Art.ink)
        .background(GameUI.Palette.panel.ignoresSafeArea())
        .onChange(of: progress?.steps, initial: true) { _, _ in game.markSeasonSeen() }
        .task(id: popped) {
            guard popped != nil else { return }
            try? await Task.sleep(nanoseconds: 200_000_000)
            guard !Task.isCancelled else { return }
            withAnimation(.easeInOut(duration: 0.2)) { popped = nil }
        }
    }

    // MARK: Header

    /// The flower and how long it still blooms.
    private func badge(_ progress: SeasonProgress) -> some View {
        HStack(spacing: 8) {
            BloomIcon(bloom: progress.bloom, size: 36)
            GameChip {
                Image(systemName: "clock.fill")
                Text(verbatim: timeLeft(progress))
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text("Time left: \(timeLeft(progress))"))
        }
    }

    /// "8d", and on the last day the hours.
    private func timeLeft(_ progress: SeasonProgress) -> String {
        if progress.daysLeft > 0 { return "\(progress.daysLeft)d" }
        return GameTime.short(GameState.dayEnd(of: Date()).timeIntervalSinceNow)
    }

    private func petals(_ progress: SeasonProgress) -> some View {
        let share: Double = progress.isComplete ? 1 : Double(progress.intoStep) / Double(max(1, progress.stepCost))
        return HStack(spacing: 10) {
            PetalIcon(bloom: progress.bloom, size: 24)
            GameProgressBar(share: share, color: progress.bloom.tint, height: 20)
            if progress.isComplete {
                Image(systemName: "checkmark.seal.fill")
                    .font(.system(size: 20, weight: .black))
                    .foregroundStyle(GameUI.Palette.green)
            } else {
                Text(verbatim: "\(progress.intoStep)/\(progress.stepCost)")
                    .font(GameUI.font(18))
                    .monospacedDigit()
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(progress.isComplete
            ? Text("All steps reached")
            : Text("\(progress.intoStep) of \(progress.stepCost) petals to the next step"))
    }

    // MARK: The track

    private func track(_ progress: SeasonProgress) -> some View {
        // The first reward that waits, else the step being filled.
        let target: Int = progress.claimable.first ?? min(progress.steps + 1, Balance.seasonSteps)
        return ScrollViewReader { proxy in
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(1...Balance.seasonSteps, id: \.self) { step in
                        SeasonStepTile(step: step, progress: progress) { claim(step) }
                            .scaleEffect(popped == step ? 1.1 : 1)
                            .zIndex(popped == step ? 1 : 0)
                            .id(step)
                    }
                }
                .padding(.horizontal, 16)
                // Room for the pop.
                .padding(.vertical, 8)
            }
            .onAppear { proxy.scrollTo(target, anchor: .center) }
        }
    }

    private func claim(_ step: Int) {
        guard game.claimSeasonStep(step) != nil else { return }
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
        guard !reduceMotion else { return }
        withAnimation(.spring(response: 0.2, dampingFraction: 0.5)) { popped = step }
    }

    // MARK: Keepsakes

    /// The emblems earned, to show one by the hive's name, then the seasons gone by.
    @ViewBuilder
    private var collection: some View {
        let emblems: [String] = game.state.season?.emblems ?? []
        let past: [SeasonRecord] = (game.state.season?.past ?? []).reversed()
        if !emblems.isEmpty || !past.isEmpty {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 10) {
                    ForEach(emblems, id: \.self) { id in emblem(id) }
                    ForEach(past) { record in pastSeason(record) }
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 2)
            }
        }
    }

    @ViewBuilder
    private func emblem(_ id: String) -> some View {
        if let bloom = game.state.bloom(ofSeason: id) {
            let isShown: Bool = game.state.season?.emblem == id
            Button {
                game.setEmblem(isShown ? nil : id)
            } label: {
                BloomEmblem(bloom: bloom, size: 42).frame(width: 56, height: 52)
            }
            .buttonStyle(TileStyle(color: isShown ? GameUI.Palette.green : GameUI.Palette.tile))
            .accessibilityLabel(Text("\(bloom.name) emblem"))
            .accessibilityAddTraits(isShown ? .isSelected : [])
            .accessibilityIdentifier("season-emblem-\(id)")
        }
    }

    private func pastSeason(_ record: SeasonRecord) -> some View {
        let bloom = Bloom.plant(record.plant)
        return HStack(spacing: 6) {
            BloomIcon(bloom: bloom, size: 32)
            Text(verbatim: "\(record.steps)/\(Balance.seasonSteps)")
                .font(GameUI.font(16))
        }
        .padding(.horizontal, 12)
        .frame(height: 52)
        .background(GameUI.Palette.tile, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(GameUI.Palette.edge, lineWidth: 2))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("\(bloom.name): \(record.steps) of \(Balance.seasonSteps) steps"))
    }
}

/// One step of the track: its number, its reward, and the button or tick under it.
private struct SeasonStepTile: View {
    let step: Int
    let progress: SeasonProgress
    let onClaim: () -> Void

    private var reward: SeasonReward { Balance.seasonReward(step: step) }
    private var isReached: Bool { step <= progress.steps }
    private var isClaimed: Bool { progress.claimed.contains(step) }

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 14, style: .continuous)
        VStack(spacing: 4) {
            content
            foot.frame(height: 38)
        }
        .padding(8)
        .frame(width: 96)
        .background(isReached ? Color.white.opacity(0.55) : GameUI.Palette.tile, in: shape)
        .overlay {
            // The ones that can only be earned this month have a gold frame.
            if reward.isKeepsake { shape.inset(by: 2).strokeBorder(GameUI.Palette.honey, lineWidth: 5) }
        }
        .overlay { shape.strokeBorder(GameUI.Palette.edge, lineWidth: 2.5) }
    }

    private var content: some View {
        VStack(spacing: 4) {
            Text(verbatim: "\(step)").font(GameUI.font(16))
            picture.frame(height: 62)
        }
        .frame(maxWidth: .infinity)
        .opacity(isReached && !isClaimed ? 1 : 0.5)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("Step \(step): \(spokenReward)"))
        .accessibilityValue(isClaimed ? Text("Claimed") : (isReached ? Text(verbatim: "") : Text("Locked")))
    }

    @ViewBuilder
    private var picture: some View {
        switch reward {
        case .honey(let amount): Amount(.honey, amount, size: 20)
        case .pollen(let amount): Amount(.pollen, amount, size: 20)
        case .jelly(let count): Amount(.royalJelly, Double(count), size: 20)
        case .decoration(let slot):
            StructureIcon(kind: .decoration,
                          variant: SeasonBook.variant(season: progress.id, plant: progress.bloom.plant, slot: slot))
        case .emblem: BloomEmblem(bloom: progress.bloom, size: 54)
        }
    }

    @ViewBuilder
    private var foot: some View {
        if isClaimed {
            Image(systemName: "checkmark")
                .font(.system(size: 20, weight: .black))
                .foregroundStyle(GameUI.Palette.green)
                .accessibilityHidden(true)
        } else if isReached {
            Button(action: onClaim) { Text("Claim") }
                .buttonStyle(ChunkyButtonStyle(color: GameUI.Palette.green, size: .small, isWide: true))
                .accessibilityLabel(Text("Claim step \(step)"))
                .accessibilityIdentifier("season-claim-\(step)")
        } else {
            Color.clear
        }
    }

    private var spokenReward: String {
        switch reward {
        case .honey(let amount): return "\(GameUI.whole(amount)) \(Art.Resource.honey.name)"
        case .pollen(let amount): return "\(GameUI.whole(amount)) \(Art.Resource.pollen.name)"
        case .jelly(let count): return "\(count) \(Art.Resource.royalJelly.name)"
        case .decoration: return progress.bloom.name
        case .emblem: return String(localized: "\(progress.bloom.name) emblem")
        }
    }
}
