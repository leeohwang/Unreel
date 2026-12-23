import SwiftUI

/// The morning report's news about the bees. Shows nothing when there is none.
struct ColonyReportCard: View {
    let colony: ColonyNews?

    var body: some View {
        if let colony, hasRows(colony) {
            ReportCard(title: "Colony") {
                ForEach(colony.grewUp, id: \.role) { change in
                    ReportRow(value: "+\(change.count)") {
                        RoleGlyph(role: change.role)
                    } label: {
                        Text(verbatim: "New \((change.count == 1 ? change.role.name : change.role.plural).lowercased())")
                    }
                }
                if let night = colony.night { nightRows(night) }
                if colony.retired > 0 {
                    ReportRow(value: "\(colony.retired)") {
                        Image(systemName: "sunset.fill").foregroundStyle(.orange)
                    } label: {
                        Text("Flew their last flight")
                    }
                }
            }
        }
    }

    /// A night with nothing to build leaves nothing to tell.
    private func hasRows(_ colony: ColonyNews) -> Bool {
        if !colony.grewUp.isEmpty || colony.retired > 0 { return true }
        guard let night = colony.night else { return false }
        return night.extra >= 60 || !night.finished.isEmpty
    }

    @ViewBuilder
    private func nightRows(_ night: NightSummary) -> some View {
        if night.extra >= 60 {
            ReportRow(value: "+" + duration(night.extra)) {
                Image(systemName: "moon.stars.fill").foregroundStyle(.indigo)
            } label: {
                Text("Night shift")
            }
        }
        if !night.finished.isEmpty {
            ReportRow(value: night.finished.map(\.name).joined(separator: ", ")) {
                Image(systemName: "hammer.fill").foregroundStyle(.brown)
            } label: {
                Text("Finished overnight")
            }
        }
    }

    /// Such as "1 hr 20 min", or "20 min" when it is under an hour.
    private func duration(_ seconds: TimeInterval) -> String {
        let minutes = Int(seconds / 60)
        let hours = minutes / 60
        let rest = minutes % 60
        if hours == 0 { return "\(rest) min" }
        return rest == 0 ? "\(hours) hr" : "\(hours) hr \(rest) min"
    }
}
