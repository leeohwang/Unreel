import SwiftUI

/// The swarm, from "not full yet" to the welcome at the new home.
struct SwarmSheet: View {
    @EnvironmentObject private var game: GameStore
    @ObservedObject private var guide = HiveGuide.shared
    @Environment(\.dismiss) private var dismiss

    @State private var newName = ""
    @State private var confirming = false

    var body: some View {
        let state = game.state
        VStack(spacing: 0) {
            GameHeader(title: title(state)) { close() }
            ScrollView {
                VStack(spacing: 12) {
                    if let arrival = state.swarm?.arrival {
                        welcome(arrival)
                    } else {
                        switch state.swarmPhase {
                        case .growing: growing(state)
                        case .fever: fever(state)
                        case .hunting: hunting(state)
                        case .ready(let site): ready(site, state)
                        }
                    }
                    if state.generation > 0, state.swarm?.arrival == nil { SwarmHomes() }
                }
                .padding(16)
                .frame(maxWidth: 680)
                .frame(maxWidth: .infinity)
            }
        }
        .background(GameUI.Palette.panel.ignoresSafeArea())
        .gameConfirm(isPresented: $confirming, title: Text("Leave this hive?"),
                     message: Text("Chambers start again at level 1."), confirm: Text("Swarm")) { leave() }
    }

    private func title(_ state: GameState) -> Text {
        if let arrival = state.swarm?.arrival { return Text(verbatim: arrival.site.name) }
        switch state.swarmPhase {
        case .growing: return Text("Swarm")
        case .fever: return Text("Swarm fever")
        case .hunting: return Text("House hunting")
        case .ready: return Text("Ready to swarm")
        }
    }

    private func close() {
        if game.state.swarm?.arrival != nil { game.markArrivalSeen() }
        dismiss()
    }

    // MARK: Not full yet

    private func growing(_ state: GameState) -> some View {
        let needs = state.swarmNeeds
        return VStack(spacing: 10) {
            need(done: needs.chamberLevel, of: needs.chamberNeeded, color: GameUI.Palette.blue) {
                Image(systemName: Art.symbol(.queensChamber))
                    .font(.system(size: 20, weight: .black))
                    .foregroundStyle(Art.color(.queensChamber))
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text("Queen's Chamber level \(needs.chamberLevel) of \(needs.chamberNeeded)"))
            need(done: needs.bees, of: needs.beesNeeded, color: GameUI.Palette.honey) { BeeIcon(size: 24) }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(Text("\(needs.bees) of \(needs.beesNeeded) bees"))
        }
        .gamePanel()
    }

    private func need<Icon: View>(done: Int, of total: Int, color: Color, @ViewBuilder icon: () -> Icon) -> some View {
        HStack(spacing: 12) {
            icon().frame(width: 30)
            GameProgressBar(share: Double(done) / Double(max(total, 1)), color: color, height: 20)
            Text(verbatim: "\(min(done, total))/\(total)").font(GameUI.font(18)).monospacedDigit()
                .frame(minWidth: 70, alignment: .trailing)
            Image(systemName: done >= total ? "checkmark.circle.fill" : "circle")
                .font(.system(size: 20, weight: .black))
                .foregroundStyle(done >= total ? GameUI.Palette.green : GameUI.Palette.gray)
        }
    }

    // MARK: Fever

    private func fever(_ state: GameState) -> some View {
        HStack(alignment: .top, spacing: 12) {
            fullHive(state)
            // Where the swarm could go, and what each place is good for.
            VStack(spacing: 8) {
                ForEach(state.sitesOnOffer, id: \.self) { site in
                    HStack(spacing: 8) {
                        Image(systemName: "house.fill")
                            .font(.system(size: 17, weight: .black))
                            .foregroundStyle(GameUI.Palette.honey)
                            .accessibilityHidden(true)
                        Text(verbatim: site.name).font(GameUI.font(16)).lineLimit(1).minimumScaleFactor(0.7)
                        Spacer(minLength: 4)
                        PerkBadge(perk: site.perk, size: 16)
                    }
                    .gamePanel(padding: 10)
                    .accessibilityElement(children: .combine)
                }
            }
            .frame(maxWidth: .infinity)
        }
    }

    /// The crowded hive, what it holds, and the button that raises the new queen.
    private func fullHive(_ state: GameState) -> some View {
        let block = state.raiseQueenBlock()
        return VStack(spacing: 10) {
            HStack(spacing: 16) {
                ZStack {
                    HexShape().fill(GameUI.Palette.honey)
                    HexShape().stroke(GameUI.Palette.edge, lineWidth: 3)
                    VStack(spacing: 2) {
                        Image(systemName: "crown.fill")
                            .font(.system(size: 28, weight: .black))
                            .foregroundStyle(Art.Resource.royalJelly.color)
                            .gameOutline()
                        HStack(spacing: 1) {
                            ForEach(0..<3, id: \.self) { _ in BeeIcon(size: 18) }
                        }
                    }
                }
                .frame(width: 96, height: 88)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(Text("The hive is full"))
                VStack(alignment: .leading, spacing: 8) {
                    HStack(spacing: 6) {
                        Text(verbatim: "\(state.bees)/\(state.beeCap)").monospacedDigit()
                        BeeIcon(size: 22)
                    }
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(Text("\(state.bees) of \(state.beeCap) bees"))
                    HStack(spacing: 6) {
                        Text(verbatim: "\(state.royalJelly)/\(Balance.queenJelly)").monospacedDigit()
                            .foregroundStyle(state.royalJelly >= Balance.queenJelly ? Art.ink : GameUI.Palette.red)
                        ResourceIcon(resource: .royalJelly, size: 22)
                    }
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(Text("\(state.royalJelly) of \(Balance.queenJelly) royal jelly"))
                }
                .font(GameUI.font(20))
            }
            Button { game.raiseQueen() } label: {
                HStack(spacing: 8) {
                    Text("Raise queen")
                    Amount(.royalJelly, Double(Balance.queenJelly), isGain: false, size: 17, isOutlined: true)
                }
            }
            .buttonStyle(ChunkyButtonStyle(color: GameUI.Palette.green, size: .large, isWide: true))
            .disabled(block != nil)
        }
        .frame(maxWidth: .infinity)
        .gamePanel()
    }

    // MARK: House hunting

    private func hunting(_ state: GameState) -> some View {
        let hunt = state.swarm?.hunt
        return VStack(spacing: 10) {
            HStack(alignment: .top, spacing: 10) {
                ForEach(hunt?.sites ?? []) { offer in
                    siteCard(offer, isFavorite: hunt?.favorite == offer.site, isDecided: false)
                }
            }
            // The one rule the player needs: acting today is what sends scouts.
            HStack(spacing: 6) {
                Text(verbatim: "+\(state.scoutsForAction(at: Date()))").font(GameUI.font(16))
                BeeIcon(size: 18)
                if sentToday(state) {
                    Image(systemName: "checkmark.circle.fill").foregroundStyle(GameUI.Palette.green)
                } else {
                    Image(systemName: "checklist")
                    Image(systemName: "book.closed.fill")
                }
            }
            .font(.system(size: 17, weight: .black))
            .foregroundStyle(GameUI.Palette.header)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(sentToday(state) ? Text("Scouts sent today") : Text("Finish a task or journal to send scouts"))
        }
    }

    private func sentToday(_ state: GameState) -> Bool {
        state.swarm?.hunt?.votedDays.contains(game.today) ?? false
    }

    private func siteCard(_ offer: SiteOffer, isFavorite: Bool, isDecided: Bool) -> some View {
        VStack(spacing: 8) {
            Text(verbatim: offer.site.name).font(GameUI.font(16)).lineLimit(1).minimumScaleFactor(0.7)
            PerkBadge(perk: offer.site.perk, size: 18)
            HStack(spacing: 6) {
                GameProgressBar(share: Double(offer.scouts) / Double(Balance.quorum), color: GameUI.Palette.blue, height: 16)
                Text(verbatim: "\(offer.scouts)/\(Balance.quorum)").font(GameUI.font(14)).monospacedDigit()
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text("\(offer.scouts) of \(Balance.quorum) scouts"))
            if !isDecided {
                Button { game.favor(offer.site) } label: {
                    if isFavorite {
                        Label("Scouting", systemImage: "checkmark")
                    } else {
                        Text("Send scouts")
                    }
                }
                .buttonStyle(ChunkyButtonStyle(color: isFavorite ? GameUI.Palette.green : GameUI.Palette.blue, size: .small, isWide: true))
                .disabled(isFavorite)
            }
        }
        .frame(maxWidth: .infinity)
        .gamePanel(padding: 10)
        .overlay {
            if isFavorite {
                RoundedRectangle(cornerRadius: 18, style: .continuous).strokeBorder(GameUI.Palette.green, lineWidth: 4)
            }
        }
    }

    // MARK: Ready

    @ViewBuilder
    private func ready(_ site: HomeSite, _ state: GameState) -> some View {
        if let plan = state.swarmPlan {
            HStack(alignment: .top, spacing: 12) {
                VStack(spacing: 8) {
                    Text(verbatim: site.name).font(GameUI.font(20))
                    PerkBadge(perk: site.perk, size: 22)
                }
                .frame(maxWidth: .infinity)
                .gamePanel()

                VStack(spacing: 10) {
                    HStack(spacing: 14) {
                        fact(Text("With you")) {
                            Amount(.bees, Double(plan.beesGoing), isGain: false, size: 18)
                            Amount(.honey, Balance.startingHoney + plan.honeyCarried, isGain: false, size: 18)
                        }
                        fact(Text("Sent back daily")) {
                            Amount(.honey, plan.honeyPerDay, size: 18)
                        }
                    }
                    // Left empty, the hive gets the name shown in gray.
                    TextField(text: $newName, prompt: Text(verbatim: state.defaultHiveName(at: site))) { Text("New hive name") }
                        .font(GameUI.font(16))
                        .textInputAutocapitalization(.words)
                        .submitLabel(.done)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 9)
                        .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(.white.opacity(0.7)))
                        .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(GameUI.Palette.edge, lineWidth: 2))
                    Button { confirming = true } label: { Text("Swarm") }
                        .buttonStyle(ChunkyButtonStyle(color: GameUI.Palette.green, size: .large, isWide: true))
                }
                .frame(maxWidth: .infinity)
                .gamePanel()
            }
        }
    }

    private func fact<Content: View>(_ title: Text, @ViewBuilder content: () -> Content) -> some View {
        VStack(spacing: 4) {
            title.font(GameUI.font(12, weight: .bold)).foregroundStyle(GameUI.Palette.header)
            HStack(spacing: 10) { content() }
        }
        .frame(maxWidth: .infinity)
    }

    private func leave() {
        guard game.liftOff(newName: newName) == nil else { return }
        newName = ""
        guide.scene.recenter()
    }

    // MARK: The new home

    private func welcome(_ arrival: SwarmArrival) -> some View {
        VStack(spacing: 12) {
            Image(systemName: "house.fill")
                .font(.system(size: 36, weight: .black))
                .foregroundStyle(GameUI.Palette.honey)
                .gameOutline()
                .accessibilityHidden(true)
            PerkBadge(perk: arrival.site.perk, size: 24)
            HStack(spacing: 18) {
                Amount(.bees, Double(arrival.bees), isGain: false, size: 20)
                Amount(.honey, arrival.honey, isGain: false, size: 20)
                HStack(spacing: 4) {
                    Amount(.honey, game.state.daughterHoneyPerDay, size: 20)
                    Text("a day").font(GameUI.font(14, weight: .bold)).foregroundStyle(GameUI.Palette.header)
                }
            }
            Button { close() } label: { Text("Build") }
                .buttonStyle(ChunkyButtonStyle(color: GameUI.Palette.green, size: .large))
        }
        .frame(maxWidth: .infinity)
        .gamePanel()
    }
}

/// "+25%" and what it applies to, for a home's lasting perk.
struct PerkBadge: View {
    let perk: SwarmPerk
    var count = 1
    var size: CGFloat = 18

    var body: some View {
        HStack(spacing: size * 0.25) {
            Text(verbatim: "+\(Int((perk.share * Double(count) * 100).rounded()))%").font(GameUI.font(size))
            icon
        }
        .padding(.horizontal, size * 0.55)
        .padding(.vertical, size * 0.2)
        .background(Capsule().fill(GameUI.Palette.panelDeep))
        .overlay(Capsule().strokeBorder(GameUI.Palette.edge, lineWidth: 2))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: "\(perk.name), +\(Int((perk.share * Double(count) * 100).rounded()))%"))
    }

    @ViewBuilder
    private var icon: some View {
        switch perk {
        case .ripening:
            HStack(spacing: 1) {
                ResourceIcon(resource: .nectar, size: size * 0.9)
                Image(systemName: "arrow.right").font(.system(size: size * 0.55, weight: .black))
                ResourceIcon(resource: .honey, size: size * 0.9)
            }
        case .nectar: ResourceIcon(resource: .nectar, size: size)
        case .building: Image(systemName: "hammer.fill").font(.system(size: size * 0.85, weight: .black)).foregroundStyle(GameUI.Palette.header)
        case .hatching: BeeIcon(size: size)
        case .pollen: ResourceIcon(resource: .pollen, size: size)
        case .honeyRoom:
            HStack(spacing: 1) {
                ResourceIcon(resource: .honey, size: size * 0.9)
                Image(systemName: "arrow.up.left.and.arrow.down.right").font(.system(size: size * 0.55, weight: .black))
            }
        }
    }
}

/// The perks the hive has collected and the colonies it left behind.
struct SwarmHomes: View {
    @EnvironmentObject private var game: GameStore

    var body: some View {
        let state = game.state
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                ForEach(SwarmPerk.allCases.filter { state.perkCount($0) > 0 }, id: \.self) { perk in
                    PerkBadge(perk: perk, count: state.perkCount(perk), size: 15)
                }
                Spacer(minLength: 0)
            }
            ForEach(state.daughters) { colony in
                HStack(spacing: 8) {
                    Image(systemName: "house.fill").foregroundStyle(GameUI.Palette.honey)
                        .accessibilityHidden(true)
                    Text(verbatim: colony.name).font(GameUI.font(15)).lineLimit(1)
                    Spacer(minLength: 8)
                    Amount(.bees, Double(colony.bees), isGain: false, size: 14)
                    Amount(.honey, Balance.daughterHoneyPerDay, size: 14)
                }
                .accessibilityElement(children: .combine)
            }
        }
        .gamePanel()
    }
}
