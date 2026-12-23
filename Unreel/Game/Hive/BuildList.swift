import SwiftUI

/// Everything that can be put on the comb, what it costs, and why it can't be built when it can't.
struct BuildList: View {
    @EnvironmentObject private var game: GameStore
    @ObservedObject private var guide = HiveGuide.shared
    @Environment(\.dismiss) private var dismiss
    @State private var variant = 0

    private struct Offer: Identifiable {
        let kind: StructureKind
        let block: GameState.BuildBlock?
        var id: StructureKind { kind }
    }

    /// What a tutorial points at comes first, then what can be built now.
    private var offers: [Offer] {
        // There is only ever one Queen's Chamber, and it is there from the start.
        let kinds = StructureKind.chambers.filter { $0 != .queensChamber } + [.wall, .decoration]
        let all = kinds.map { Offer(kind: $0, block: game.state.placeBlock($0)) }
        let sorted = all.filter { $0.block == nil } + all.filter { $0.block != nil }
        return sorted.filter { guide.isSpotlit(.buildItem($0.kind)) } + sorted.filter { !guide.isSpotlit(.buildItem($0.kind)) }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                LazyVStack(spacing: 12) {
                    ForEach(offers) { offer in card(offer) }
                }
                .padding(16)
            }
            .navigationTitle(Text("Build"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close") { dismiss() }
                }
            }
        }
    }

    private func card(_ offer: Offer) -> some View {
        let kind = offer.kind
        let isOpen = offer.block == nil && guide.allows(.buildItem(kind))
        return VStack(alignment: .leading, spacing: 10) {
            Button {
                guide.startPlacing(kind, variant: variant)
            } label: {
                row(offer)
            }
            .buttonStyle(.plain)
            .disabled(!isOpen)
            .accessibilityElement(children: .combine)
            .accessibilityAddTraits(.isButton)
            .accessibilityHint(isOpen ? Text("Lets you choose a place for it.") : Text(verbatim: ""))
            .accessibilityAction(named: Text("Place at the suggested spot")) {
                if isOpen { guide.placeAtSuggestedSpot(kind, variant: variant) }
            }
            if kind == .decoration { looks(isOpen: isOpen) }
        }
        .padding(12)
        .background(Color.primary.opacity(0.06), in: RoundedRectangle(cornerRadius: 16))
        .hiveSpotlight(guide.isSpotlit(.buildItem(kind)))
        .hiveFrame(.buildItem(kind), inSheet: true)
        .opacity(isOpen ? 1 : 0.62)
    }

    private func row(_ offer: Offer) -> some View {
        let kind = offer.kind
        let cost = Balance.cost(kind, toLevel: 1)
        let limit = Balance.maxCount(kind, chamberLevel: game.state.level(.queensChamber))
        return HStack(alignment: .top, spacing: 12) {
            StructureIcon(kind: kind, variant: kind == .decoration ? variant : 0)
                .frame(width: 68, height: 68)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 4) {
                HStack(alignment: .firstTextBaseline) {
                    Text(verbatim: kind.name).font(.headline)
                    Spacer(minLength: 8)
                    Text("\(game.state.count(kind)) of \(limit)")
                        .font(.subheadline.monospacedDigit())
                        .foregroundStyle(.secondary)
                        .accessibilityLabel(Text("You have \(game.state.count(kind)) of \(limit)."))
                }
                Text(verbatim: kind.blurb)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                HiveCost(honey: cost.honey, seconds: cost.seconds)
                if let block = offer.block {
                    Text(verbatim: HiveText.reason(block, for: kind))
                        .font(.footnote.weight(.medium))
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .multilineTextAlignment(.leading)
        }
        .contentShape(Rectangle())
    }

    /// The eight decorations to choose from. Choosing one goes straight on to placing it.
    private func looks(isOpen: Bool) -> some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(0..<Balance.decorationVariants, id: \.self) { look in
                    Button {
                        variant = look
                        guide.startPlacing(.decoration, variant: look)
                    } label: {
                        StructureIcon(kind: .decoration, variant: look)
                            .frame(width: 52, height: 58)
                            .padding(4)
                            .background(Color.primary.opacity(0.07), in: RoundedRectangle(cornerRadius: 10))
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(Text(verbatim: HiveText.name(.decoration, variant: look)))
                    .accessibilityAction(named: Text("Place at the suggested spot")) {
                        if isOpen { guide.placeAtSuggestedSpot(.decoration, variant: look) }
                    }
                }
            }
        }
        .disabled(!isOpen)
    }
}

/// A structure's picture as it stands on the comb.
struct StructureIcon: View {
    let kind: StructureKind
    var level = 1
    var variant = 0

    var body: some View {
        Image(uiImage: HiveTextures.picture(kind, level: max(level, 1), variant: variant))
            .resizable()
            .scaledToFit()
    }
}
