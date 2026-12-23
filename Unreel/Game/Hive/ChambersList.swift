import SwiftUI

/// Everything on the comb as a plain list: the way to it without finding it in the
/// world, which VoiceOver needs.
struct ChambersList: View {
    @EnvironmentObject private var game: GameStore
    @ObservedObject private var guide = HiveGuide.shared
    @Environment(\.dismiss) private var dismiss

    /// Chambers in their usual order, then walls and decorations.
    private var structures: [Structure] {
        let order = StructureKind.allCases
        return order.flatMap { kind in game.state.structures.filter { $0.kind == kind } }
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                GameHeader(title: Text("Chambers")) { dismiss() }
                ScrollView {
                    VStack(spacing: 10) {
                        Button {
                            guide.openBuildList()
                        } label: {
                            HStack(spacing: 8) {
                                Image(systemName: "hammer.fill")
                                Text("Build")
                            }
                        }
                        .buttonStyle(ChunkyButtonStyle(color: GameUI.Palette.honey, size: .large, isWide: true))
                        .disabled(!guide.allows(.buildButton))
                        .accessibilityLabel(Text("Build something new"))
                        LazyVGrid(columns: GameColumns.two, spacing: 10) {
                            ForEach(structures) { structure in
                                NavigationLink {
                                    StructureSheet(structureID: structure.id)
                                        .toolbar(.hidden, for: .navigationBar)
                                } label: {
                                    row(structure)
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                    .padding(16)
                }
            }
            .background(GameUI.Palette.panel.ignoresSafeArea())
            .toolbar(.hidden, for: .navigationBar)
        }
    }

    private func row(_ structure: Structure) -> some View {
        HStack(spacing: 12) {
            StructureIcon(kind: structure.kind, level: structure.level, variant: structure.variant ?? 0)
                .frame(width: 54, height: 54)
                .accessibilityHidden(true)
            Text(verbatim: HiveText.name(structure.kind, variant: structure.variant))
                .font(GameUI.font(17))
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            Spacer(minLength: 0)
            if !structure.kind.isInstant { status(structure) }
        }
        .gamePanel(padding: 10)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
        .accessibilityHint(Text("Shows details."))
    }

    @ViewBuilder
    private func status(_ structure: Structure) -> some View {
        if let build = game.state.build(for: structure.id) {
            let left = game.state.projectedFinish(of: build).timeIntervalSinceNow
            GameChip {
                Image(systemName: "hammer.fill").foregroundStyle(GameUI.Palette.honey)
                Text(verbatim: GameTime.short(left))
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text("Builders are working on level \(build.toLevel)."))
        } else {
            HiveLevelBadge(level: structure.level, size: 38)
        }
    }
}
