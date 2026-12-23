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
            List {
                Section {
                    Button {
                        guide.openBuildList()
                    } label: {
                        Label("Build something new", systemImage: "plus.hexagon.fill")
                    }
                    .disabled(!guide.allows(.buildButton))
                }
                Section {
                    ForEach(structures) { structure in
                        NavigationLink {
                            StructureSheet(structureID: structure.id)
                                .navigationBarTitleDisplayMode(.inline)
                        } label: {
                            row(structure)
                        }
                    }
                }
            }
            .navigationTitle(Text("Chambers"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
    }

    private func row(_ structure: Structure) -> some View {
        HStack(spacing: 12) {
            Image(systemName: Art.symbol(structure.kind))
                .foregroundStyle(Art.ink)
                .frame(width: 36, height: 32)
                .background(Art.color(structure.kind), in: HexShape())
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(verbatim: HiveText.name(structure.kind, variant: structure.variant)).font(.headline)
                if !structure.kind.isInstant {
                    status(structure)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityHint(Text("Shows details."))
    }

    private func status(_ structure: Structure) -> Text {
        if let build = game.state.build(for: structure.id) {
            return Text("Builders are working on level \(build.toLevel).")
        }
        return Text("Level \(structure.level)")
    }
}
