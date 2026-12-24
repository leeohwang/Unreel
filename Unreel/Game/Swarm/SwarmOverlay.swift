import SwiftUI

/// The swarm on the hive screen: one chip under the badge, and the sheet it opens.
///
/// The chip appears once the Queen's Chamber is at its top level (or the hive has
/// swarmed before). It keeps its own state, so the hive screen only has to place it.
struct SwarmOverlay: View {
    @EnvironmentObject private var game: GameStore
    @ObservedObject private var guide = HiveGuide.shared
    /// Whether the hive is in front with nothing over it.
    let canShow: Bool

    @State private var isOpen = false
    /// The phase the player was last shown, so news opens the sheet only once.
    @AppStorage("nectar.swarm.shown") private var shown = ""

    var body: some View {
        let state = game.state
        Group {
            if isVisible(state) {
                Button { isOpen = true } label: { chip(state) }
                    .buttonStyle(.plain)
                    .accessibilityLabel(label(state))
                    .accessibilityValue(value(state))
            }
        }
        .fixedSize()
        .dynamicTypeSize(...DynamicTypeSize.xxLarge)
        .onChange(of: canShow, initial: true) { _, _ in showNews() }
        .onChange(of: newsKey(state)) { _, _ in showNews() }
        .sheet(isPresented: $isOpen, onDismiss: {
            // Swiping the welcome away counts as having seen it.
            if game.state.swarm?.arrival != nil { game.markArrivalSeen() }
        }) {
            SwarmSheet()
                .environmentObject(game)
                .presentationDetents([.large])
        }
    }

    private func isVisible(_ state: GameState) -> Bool {
        guard state.introDone, !state.swarmHeld else { return false }
        return state.swarmPhase != .growing || state.generation > 0
            || state.level(.queensChamber) >= Balance.maxLevel
    }

    @ViewBuilder
    private func chip(_ state: GameState) -> some View {
        switch state.swarmPhase {
        case .growing:
            if state.level(.queensChamber) >= Balance.maxLevel {
                let needs = state.swarmNeeds
                SwarmChip(symbol: "crown.fill", tint: Art.Resource.royalJelly.color) {
                    Text(verbatim: "\(needs.bees)/\(needs.beesNeeded)")
                    BeeIcon(size: 14)
                }
            } else {
                SwarmChip(symbol: "house.fill", tint: GameUI.Palette.honey) {
                    Text(verbatim: "\(state.generation + 1)")
                }
            }
        case .fever:
            SwarmChip(symbol: "crown.fill", tint: Art.Resource.royalJelly.color) { Text("Swarm") }
        case .hunting:
            // The player's own site, not the leading one.
            SwarmChip(symbol: "binoculars.fill", tint: GameUI.Palette.blue) {
                Text(verbatim: "\(favoriteScouts(state))/\(Balance.quorum)")
                BeeIcon(size: 14)
                if rivalLeads(state) {
                    Image(systemName: "exclamationmark.circle.fill").foregroundStyle(.white, GameUI.Palette.red)
                }
            }
        case .ready:
            SwarmChip(symbol: "checkmark.seal.fill", tint: GameUI.Palette.green) { Text("Swarm") }
        }
    }

    /// Scouts at the site the player picked (0 before a pick).
    private func favoriteScouts(_ state: GameState) -> Int {
        guard let hunt = state.swarm?.hunt, let favorite = hunt.favorite else { return 0 }
        return hunt.scouts(at: favorite)
    }

    /// Whether more scouts are at some other site than at the player's.
    private func rivalLeads(_ state: GameState) -> Bool {
        guard let hunt = state.swarm?.hunt else { return false }
        let mine = favoriteScouts(state)
        return hunt.sites.contains { $0.site != hunt.favorite && $0.scouts > mine }
    }

    private func label(_ state: GameState) -> Text {
        switch state.swarmPhase {
        case .growing: return Text("Swarm")
        case .fever: return Text("Swarm fever: a new queen can be raised")
        case .hunting: return Text("Scouts are house hunting")
        case .ready(let site): return Text("The swarm is ready to leave for \(site.name)")
        }
    }

    private func value(_ state: GameState) -> Text {
        guard state.swarmPhase == .hunting else { return Text(verbatim: "") }
        let scouts = favoriteScouts(state)
        return rivalLeads(state)
            ? Text("\(scouts) of \(Balance.quorum) scouts, another site leads")
            : Text("\(scouts) of \(Balance.quorum) scouts")
    }

    /// Changes when there is something new to show: fever begins, a site wins, the swarm lands.
    private func newsKey(_ state: GameState) -> String {
        if state.swarm?.arrival != nil { return "arrival \(state.generation)" }
        switch state.swarmPhase {
        case .fever: return "fever \(state.generation)"
        case .ready: return "ready \(state.generation)"
        case .growing, .hunting: return ""
        }
    }

    /// Opens the sheet by itself the first time swarm fever starts and when a site has its quorum.
    private func showNews() {
        let key = newsKey(game.state)
        guard canShow, !isOpen, guide.openSheet == nil, !key.isEmpty, key != shown else { return }
        shown = key
        isOpen = true
    }
}

/// A small tappable chip over the hive, in the shared game style.
struct SwarmChip<Content: View>: View {
    let symbol: String
    let tint: Color
    @ViewBuilder var content: Content

    var body: some View {
        GameChip {
            Image(systemName: symbol).foregroundStyle(tint)
            content.monospacedDigit()
        }
        .lineLimit(1)
        .contentShape(Capsule())
    }
}
