import SwiftUI

/// The morning report's news about the bees, as tiles for its grid. Shows nothing when
/// there is none.
struct ColonyReportCard: View {
    let colony: ColonyNews?

    /// Less extra building than this is not worth a tile.
    static let leastExtra: TimeInterval = 60

    var body: some View {
        if let colony {
            ForEach(colony.grewUp, id: \.role) { change in
                let name = change.count == 1 ? change.role.name : change.role.plural
                ReportTile(value: "+\(change.count)", label: Text(verbatim: name), caption: name) {
                    RoleGlyph(role: change.role, size: 38)
                }
            }
            if let night = colony.night, night.extra >= Self.leastExtra {
                // Whole minutes, such as "+1h 20m".
                ReportTile(value: "+" + GameTime.short((night.extra / 60).rounded(.down) * 60),
                           label: Text("Building time gained by the night shift")) {
                    Image(systemName: "moon.stars.fill").foregroundStyle(GameUI.Palette.blue)
                }
            }
            if colony.retired > 0 {
                ReportTile(value: "-\(colony.retired)", label: Text("Bees that left of old age")) {
                    Image(systemName: "sunset.fill").foregroundStyle(Color.orange)
                }
            }
        }
    }
}
