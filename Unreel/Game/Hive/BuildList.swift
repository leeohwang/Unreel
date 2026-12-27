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
        VStack(spacing: 0) {
            GameHeader(title: Text("Build")) { dismiss() }
            ScrollView {
                LazyVGrid(columns: GameColumns.two, spacing: 10) {
                    ForEach(offers) { offer in card(offer) }
                }
                .padding(16)
            }
        }
        .background(GameUI.Palette.panel.ignoresSafeArea())
    }

    private func card(_ offer: Offer) -> some View {
        let kind = offer.kind
        let isOpen = offer.block == nil && guide.allows(.buildItem(kind))
        return VStack(alignment: .leading, spacing: 10) {
            Button {
                guide.startPlacing(kind, variant: variant)
            } label: {
                row(offer, isOpen: isOpen)
            }
            .buttonStyle(GameRowStyle())
            .disabled(!isOpen)
            .accessibilityElement(children: .combine)
            .accessibilityAddTraits(.isButton)
            .accessibilityHint(hint(offer, isOpen: isOpen))
            .accessibilityAction(named: Text("Place at the suggested spot")) {
                if isOpen { guide.placeAtSuggestedSpot(kind, variant: variant) }
            }
            if kind == .decoration { looks(isOpen: isOpen) }
        }
        .gamePanel(padding: 10)
        .hiveSpotlight(guide.isSpotlit(.buildItem(kind)), cornerRadius: 18)
        .hiveFrame(.buildItem(kind), inSheet: true)
        .opacity(isOpen ? 1 : 0.85)
    }

    /// Spoken only: a red price says it on screen.
    private func hint(_ offer: Offer, isOpen: Bool) -> Text {
        if isOpen { return Text("Lets you choose a place for it.") }
        guard let block = offer.block, HiveText.isShortOfHoney(block) else { return Text(verbatim: "") }
        return Text(verbatim: HiveText.explanation(block, for: offer.kind))
    }

    /// The picture, the name with how many there are and how long it takes, and the price.
    private func row(_ offer: Offer, isOpen: Bool) -> some View {
        let kind = offer.kind
        let cost = Balance.cost(kind, toLevel: 1)
        let limit = Balance.maxCount(kind, chamberLevel: game.state.level(.queensChamber))
        return HStack(spacing: 10) {
            // A wall piece joined on both sides says "wall" better than a lone post.
            StructureIcon(kind: kind, variant: kind == .decoration ? variant : kind == .wall ? 1 | 8 : 0)
                .frame(width: 72, height: 72)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 6) {
                Text(verbatim: kind.name)
                    .font(GameUI.font(18))
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                HStack(spacing: 12) {
                    Text(verbatim: "\(game.state.countTowardLimit(kind))/\(limit)")
                        .font(GameUI.font(15))
                        .accessibilityLabel(Text("You have \(game.state.countTowardLimit(kind)) of \(limit)."))
                    if cost.seconds > 0 { HiveClock(seconds: cost.seconds, size: 15) }
                }
            }
            Spacer(minLength: 0)
            VStack(spacing: 6) {
                if let block = offer.block { HiveBlockBadge(block: block, kind: kind) }
                if !isLocked(offer) {
                    price(cost.honey, isShort: HiveText.isShortOfHoney(offer.block), isOpen: isOpen)
                }
            }
        }
        .contentShape(Rectangle())
    }

    /// Honey can't buy it now, so its lock takes the place of the price.
    private func isLocked(_ offer: Offer) -> Bool {
        if case .atLimit? = offer.block { return true }
        return false
    }

    /// Looks like a button; the whole row is the real one.
    private func price(_ honey: Double, isShort: Bool, isOpen: Bool) -> some View {
        HiveCost(honey: honey, seconds: 0, isShort: isShort, size: 18)
            .foregroundStyle(.white)
            .gameOutline()
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .background { ChunkySlab(color: isOpen ? GameUI.Palette.green : GameUI.Palette.gray) }
            .padding(.bottom, 4)
    }

    /// The season's flowers the hive owns, then the eight usual decorations. Choosing one
    /// goes straight on to placing it.
    private func looks(isOpen: Bool) -> some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(game.state.seasonDecorations + Array(0..<Balance.decorationVariants), id: \.self) { look in
                    Button {
                        variant = look
                        guide.startPlacing(.decoration, variant: look)
                    } label: {
                        StructureIcon(kind: .decoration, variant: look)
                            .frame(width: 52, height: 58)
                            .padding(4)
                            .background(GameUI.Palette.tile, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                            .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).strokeBorder(GameUI.Palette.edge, lineWidth: 2))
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
