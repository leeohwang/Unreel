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
        NavigationStack {
            GeometryReader { proxy in
                if proxy.size.width > proxy.size.height {
                    // Landscape: the map stays put on the left, the lists scroll beside it.
                    HStack(alignment: .top, spacing: 16) {
                        map(game.state.meadowNow)
                            .aspectRatio(1, contentMode: .fit)
                        ScrollView {
                            VStack(alignment: .leading, spacing: 16) {
                                dances(game.openDances)
                                pickedDetail(game.state.meadowNow)
                                scouts
                            }
                        }
                    }
                    .padding(16)
                } else {
                    ScrollView {
                        VStack(alignment: .leading, spacing: 16) {
                            dances(game.openDances)
                            map(game.state.meadowNow)
                            pickedDetail(game.state.meadowNow)
                            scouts
                        }
                        .padding(16)
                    }
                }
            }
            .navigationTitle(Text("Meadow"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close") { dismiss() }
                }
            }
            .fullScreenCover(item: $dancing) { dance in
                DanceScreen(dance: dance)
            }
        }
    }

    // MARK: Dances

    @ViewBuilder
    private func dances(_ open: [Dance]) -> some View {
        if !open.isEmpty {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 10) {
                    ForEach(open) { dance in danceChip(dance) }
                }
            }
        }
    }

    private func danceChip(_ dance: Dance) -> some View {
        Button {
            dancing = dance
        } label: {
            HStack(spacing: 8) {
                BeeIcon(size: 26)
                Text(verbatim: dance.scout).font(.headline)
            }
            .foregroundStyle(Art.ink)
            .padding(.horizontal, 16)
            .frame(minHeight: 48)
            .background(Art.Resource.nectar.color, in: Capsule())
            .overlay(Capsule().strokeBorder(Art.ink.opacity(0.5), lineWidth: 2))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text("\(dance.scout) is dancing"))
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
            .font(.caption.weight(.bold).monospacedDigit())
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
            VStack(alignment: .leading, spacing: 2) {
                Text(verbatim: patch.flower.name).font(.headline)
                Text(verbatim: "\(patch.direction) · \(MeadowFormat.distance(patch.distance))")
                    .font(.subheadline)
                if let scout = patch.foundBy {
                    Text("Found by \(scout)").font(.subheadline)
                }
            }
            Spacer(minLength: 8)
            trips(patch.visits)
                .font(.subheadline.weight(.semibold).monospacedDigit())
        }
        .padding(12)
        .background(Color.primary.opacity(0.06), in: RoundedRectangle(cornerRadius: 16))
        .accessibilityElement(children: .combine)
    }

    private func trips(_ count: Int) -> Text {
        count == 1 ? Text("1 trip") : Text("\(count) trips")
    }

    // MARK: Scouts

    private var scouts: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Scouts")
                .font(.title3.bold())
                .accessibilityAddTraits(.isHeader)
            ForEach(game.state.scouts) { scout in
                scoutRow(scout, record: game.state.record(of: scout.name))
            }
        }
    }

    private func scoutRow(_ scout: ScoutProfile, record: ScoutRecord) -> some View {
        HStack(spacing: 12) {
            BeeIcon(size: 38)
            VStack(alignment: .leading, spacing: 2) {
                Text(verbatim: scout.name).font(.headline)
                Text(verbatim: scout.trait)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                if record.trips > 0 { stats(record) }
            }
            Spacer(minLength: 8)
            FlowerIcon(flower: scout.favorite, size: 30)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(Text("Favorite flower: \(scout.favorite.name)"))
                .accessibilityHidden(false)
        }
        .padding(12)
        .background(Color.primary.opacity(0.06), in: RoundedRectangle(cornerRadius: 16))
        .accessibilityElement(children: .combine)
    }

    private func stats(_ record: ScoutRecord) -> some View {
        HStack(spacing: 12) {
            trips(record.trips)
            if record.dancesRead > 0 {
                Text("\(record.readRight)/\(record.dancesRead) dances read right")
            }
        }
        .font(.footnote.weight(.semibold).monospacedDigit())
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
            .sheet(isPresented: $isOpen) { MeadowScreen() }
    }

    private var pulse: Animation {
        isPulsing
            ? Animation.easeInOut(duration: 0.9).repeatForever(autoreverses: true)
            : Animation.easeInOut(duration: 0.2)
    }

    @ViewBuilder
    private func badge(_ count: Int) -> some View {
        if count > 0 {
            Text(verbatim: "\(count)")
                .font(.caption2.weight(.heavy).monospacedDigit())
                .foregroundStyle(Art.ink)
                .frame(width: 20, height: 20)
                .background(Art.Resource.honey.color, in: Circle())
                .offset(x: 5, y: -5)
                .allowsHitTesting(false)
                .accessibilityHidden(true)
        }
    }
}
