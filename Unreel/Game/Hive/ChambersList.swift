import SwiftUI

/// The six structures as a plain list: the way to them without finding them in the
/// world, which VoiceOver needs.
struct ChambersList: View {
    @EnvironmentObject private var game: GameStore
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List(StructureKind.allCases, id: \.self) { kind in
                NavigationLink {
                    StructureSheet(kind: kind)
                        .navigationBarTitleDisplayMode(.inline)
                } label: {
                    row(kind)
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

    private func row(_ kind: StructureKind) -> some View {
        HStack(spacing: 12) {
            Image(systemName: Art.symbol(kind))
                .foregroundStyle(Art.ink)
                .frame(width: 36, height: 32)
                .background(Art.color(kind), in: HexShape())
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(verbatim: kind.name).font(.headline)
                status(kind)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityHint(Text("Shows details and upgrades."))
    }

    private func status(_ kind: StructureKind) -> Text {
        if let build = game.state.builds.first(where: { $0.kind == kind }) {
            return Text("Builders are working on level \(build.toLevel).")
        }
        let level = game.state.level(kind)
        return level == 0 ? Text("Not built yet.") : Text("Level \(level)")
    }
}
