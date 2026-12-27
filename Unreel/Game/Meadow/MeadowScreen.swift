import SwiftUI

/// The meadow: who is dancing now, the flower patches found so far, and the scouts.
struct MeadowScreen: View {
    @EnvironmentObject private var game: GameStore
    @Environment(\.dismiss) private var dismiss
    @State private var dancing: Dance?
    /// Kept as a flower, not an id: until the first trip lands the meadow is not saved yet,
    /// and its patches get new ids each time it is read.
    @State private var selected: Flower?

    init() {}

    var body: some View {
        VStack(spacing: 0) {
            GameHeader(title: Text("Meadow")) { dismiss() }
            GeometryReader { proxy in
                if proxy.size.width > proxy.size.height {
                    // Landscape: the map stays put on the left, the lists scroll beside it.
                    HStack(alignment: .top, spacing: 16) {
                        map(game.state.meadowNow)
                            .aspectRatio(1, contentMode: .fit)
                        ScrollView {
                            VStack(alignment: .leading, spacing: 12) {
                                dances(game.openDances)
                                pickedDetail(game.state.meadowNow)
                                if game.state.unlocked(.scouts) { scouts }
                            }
                        }
                    }
                    .padding(16)
                } else {
                    ScrollView {
                        VStack(alignment: .leading, spacing: 12) {
                            dances(game.openDances)
                            map(game.state.meadowNow)
                            pickedDetail(game.state.meadowNow)
                            if game.state.unlocked(.scouts) { scouts }
                        }
                        .padding(16)
                    }
                }
            }
        }
        .background(GameUI.Palette.panel.ignoresSafeArea())
        .fullScreenCover(item: $dancing) { dance in
            DanceScreen(dance: dance)
        }
    }

    // MARK: Dances

    @ViewBuilder
    private func dances(_ open: [Dance]) -> some View {
        if !open.isEmpty {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 10) {
                    ForEach(open) { dance in danceChip(dance, number: number(of: dance, in: open)) }
                }
            }
        }
    }

    /// 1, 2... when the same scout has more than one dance waiting, so they can be told apart.
    private func number(of dance: Dance, in open: [Dance]) -> Int? {
        let hers = open.filter { $0.scout == dance.scout }
        guard hers.count > 1, let i = hers.firstIndex(where: { $0.id == dance.id }) else { return nil }
        return i + 1
    }

    /// "2, +5 Nectar"
    private func spokenDetail(_ dance: Dance, number: Int?) -> String {
        let bonus = "+\(GameUI.whole(dance.bonus)) \(Art.Resource.nectar.name)"
        guard let number else { return bonus }
        return "\(number), \(bonus)"
    }

    private func danceChip(_ dance: Dance, number: Int?) -> some View {
        Button {
            dancing = dance
        } label: {
            HStack(spacing: 8) {
                // Room for her picture, which is laid on top: the button's outline is for words
                // and would turn her into a dark blob.
                Color.clear.frame(width: 34, height: 34)
                Text(verbatim: dance.scout)
                if let number {
                    Text(verbatim: "\(number)")
                        .font(GameUI.font(14))
                        .frame(width: 24, height: 24)
                        .background(Circle().fill(GameUI.Palette.header))
                        .overlay(Circle().strokeBorder(GameUI.Palette.edge, lineWidth: 2))
                }
                Amount(.nectar, dance.bonus, size: 15, isOutlined: true)
            }
        }
        .buttonStyle(ChunkyButtonStyle(color: GameUI.Palette.honey))
        .overlay(alignment: .leading) {
            BeePortrait(look: .scout, size: 42)
                .padding(.leading, 14)
                .padding(.bottom, 4)
                .allowsHitTesting(false)
        }
        .accessibilityLabel(Text("\(dance.scout) is dancing"))
        .accessibilityValue(Text(verbatim: spokenDetail(dance, number: number)))
    }

    // MARK: The map

    private func map(_ meadow: Meadow) -> some View {
        let found: [FlowerPatch] = meadow.found
        let picked: FlowerPatch? = found.first { $0.flower == selected }
        return MeadowMap(patches: found, sunBearing: Sun.bearing(at: Date()), selected: picked?.id,
                         onTap: { patch in selected = patch.flower })
            .overlay(alignment: .topTrailing) {
                counter(found: found.count, total: meadow.patches.count)
            }
    }

    @ViewBuilder
    private func pickedDetail(_ meadow: Meadow) -> some View {
        if let picked = meadow.found.first(where: { $0.flower == selected }) { detail(picked) }
    }

    private func counter(found: Int, total: Int) -> some View {
        Text("\(found) of \(total)")
            .font(GameUI.font(12))
            .foregroundStyle(Art.ink)
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(Color.white.opacity(0.7), in: Capsule())
            .padding(8)
            .allowsHitTesting(false)
            .accessibilityLabel(Text("\(found) of \(total) patches found"))
    }

    private func detail(_ patch: FlowerPatch) -> some View {
        HStack(spacing: 12) {
            FlowerIcon(flower: patch.flower, size: 40)
            Text(verbatim: patch.flower.name).font(GameUI.font(17))
            Spacer(minLength: 8)
            Text(verbatim: MeadowFormat.distance(patch.distance)).font(GameUI.font(15))
            trips(patch.visits)
        }
        .foregroundStyle(Art.ink)
        .gamePanel(cornerRadius: 16, padding: 12)
        .accessibilityElement(children: .combine)
    }

    private func trips(_ count: Int) -> some View {
        fact(BeeRole.forager.symbol, "\(count)", spoken: count == 1 ? Text("1 trip") : Text("\(count) trips"))
    }

    private func fact(_ symbol: String, _ value: String, spoken: Text) -> some View {
        HStack(spacing: 4) {
            Image(systemName: symbol)
            Text(verbatim: value)
        }
        .font(GameUI.font(15))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(spoken)
    }

    // MARK: Scouts

    private var scouts: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Scouts")
                .font(GameUI.font(18))
                .foregroundStyle(Art.ink)
                .accessibilityAddTraits(.isHeader)
            ForEach(game.state.scouts) { scout in
                scoutRow(scout, record: game.state.record(of: scout.name))
            }
        }
    }

    private func scoutRow(_ scout: ScoutProfile, record: ScoutRecord) -> some View {
        HStack(spacing: 12) {
            BeePortrait(look: .scout, size: 46)
            Text(verbatim: scout.name).font(GameUI.font(17))
            Spacer(minLength: 8)
            if record.trips > 0 { stats(record) }
            FlowerIcon(flower: scout.favorite, size: 30)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(Text("Favorite flower: \(scout.favorite.name)"))
                .accessibilityHidden(false)
        }
        .foregroundStyle(Art.ink)
        .gamePanel(cornerRadius: 16, padding: 12)
        .accessibilityElement(children: .combine)
    }

    private func stats(_ record: ScoutRecord) -> some View {
        HStack(spacing: 12) {
            trips(record.trips)
            if record.dancesRead > 0 {
                fact("checkmark.circle.fill", "\(record.readRight)/\(record.dancesRead)",
                     spoken: Text("\(record.readRight)/\(record.dancesRead) dances read right"))
            }
        }
    }
}

/// The round button on the hive screen that opens the meadow. It pulses while a scout is dancing.
struct MeadowButton: View {
    @EnvironmentObject private var game: GameStore
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isOpen = false
    @State private var isPulsing = false

    init() {}

    var body: some View {
        let count: Int = game.openDances.count
        let shouldPulse: Bool = count > 0 && !reduceMotion
        return HiveRoundButton(symbol: "map.fill", label: Text("Meadow")) { isOpen = true }
            .accessibilityValue(count > 0 ? Text("\(count) dancing") : Text(verbatim: ""))
            .overlay(alignment: .topTrailing) { badge(count) }
            .scaleEffect(isPulsing ? 1.08 : 1)
            .animation(pulse, value: isPulsing)
            .onAppear { isPulsing = shouldPulse }
            .onChange(of: shouldPulse) { _, new in isPulsing = new }
            .sheet(isPresented: $isOpen) { MeadowScreen().huneeExplains(.meadow) }
    }

    private var pulse: Animation {
        isPulsing
            ? Animation.easeInOut(duration: 0.9).repeatForever(autoreverses: true)
            : Animation.easeInOut(duration: 0.2)
    }

    @ViewBuilder
    private func badge(_ count: Int) -> some View {
        if count > 0 {
            CountBadge(count: count)
                .offset(x: 6, y: -6)
                .allowsHitTesting(false)
                .accessibilityHidden(true)
        }
    }
}
