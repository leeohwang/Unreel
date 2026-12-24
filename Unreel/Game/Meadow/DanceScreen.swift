import SwiftUI

/// Watch a scout's dance, then tap the patch on the map that she is dancing for.
struct DanceScreen: View {
    @EnvironmentObject private var game: GameStore
    @Environment(\.dismiss) private var dismiss
    private let dance: Dance
    /// The meadow as it was when the screen opened, so the answer can still be shown afterwards.
    @State private var patches: [FlowerPatch] = []
    @State private var picked: UUID?
    @State private var result: GameState.DanceRead?
    @State private var showsHelp = false

    init(dance: Dance) {
        self.dance = dance
    }

    var body: some View {
        GeometryReader { proxy in
            if proxy.size.width > proxy.size.height {
                // Landscape: the dance, the map, then the reading down the side.
                HStack(spacing: 14) {
                    floor
                    map
                    VStack(spacing: 8) {
                        // The column is too narrow for the title to share a row with the buttons.
                        HStack(spacing: 8) {
                            closeButton
                            Spacer(minLength: 0)
                            if result == nil { bonus }
                            helpButton
                        }
                        title
                        Spacer(minLength: 0)
                        bottom
                    }
                    .frame(minWidth: 200, maxWidth: .infinity)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                VStack(spacing: 12) {
                    titleRow
                    floor
                    map
                    Spacer(minLength: 0)
                    bottom
                }
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 8)
        .foregroundStyle(Art.ink)
        .background(GameUI.Palette.panel.ignoresSafeArea())
        .onAppear {
            if patches.isEmpty { patches = game.state.meadowNow.found }
        }
        .sensoryFeedback(trigger: result) { _, new in
            DanceScreen.feedback(for: new)
        }
    }

    private static func feedback(for result: GameState.DanceRead?) -> SensoryFeedback? {
        guard let result else { return nil }
        switch result {
        case .right: return SensoryFeedback.success
        case .wrong: return SensoryFeedback.error
        case .gone: return SensoryFeedback.warning
        }
    }

    private var known: [FlowerPatch] { patches.isEmpty ? game.state.meadowNow.found : patches }

    private func patch(_ id: UUID) -> FlowerPatch? { known.first { $0.id == id } }

    // MARK: Title

    private var titleRow: some View {
        HStack(spacing: 8) {
            closeButton
            title
            if result == nil { bonus }
            helpButton
        }
    }

    private var closeButton: some View {
        HiveRoundButton(symbol: "xmark", label: Text("Close")) { dismiss() }
    }

    private var title: some View {
        Text("\(dance.scout) is dancing")
            .font(GameUI.font(20))
            .lineLimit(1)
            .minimumScaleFactor(0.6)
            .frame(maxWidth: .infinity)
            .accessibilityAddTraits(.isHeader)
    }

    private var bonus: some View {
        Amount(.nectar, dance.bonus, size: 15)
            .fixedSize()
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(Art.Resource.nectar.color.opacity(0.25), in: Capsule())
    }

    private var helpButton: some View {
        HiveRoundButton(symbol: "questionmark", label: Text("How to read a dance")) { showsHelp = true }
            .popover(isPresented: $showsHelp) {
                help.presentationCompactAdaptation(.popover)
            }
    }

    private var help: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Up on the comb means toward the sun.")
            Text("The angle of her run is the angle from the sun to the flowers.")
            Text("A longer run means farther away.")
        }
        .font(.callout)
        .fixedSize(horizontal: false, vertical: true)
        .frame(width: 260, alignment: .leading)
        .padding(18)
    }

    // MARK: The dance and the map

    @ViewBuilder
    private var floor: some View {
        if let truth = patch(dance.patchID) {
            DanceFloor(dance: dance, patch: truth, tempo: ScoutProfile.named(dance.scout).tempo)
                .aspectRatio(1, contentMode: .fit)
                .frame(maxWidth: 320, maxHeight: 320)
        }
    }

    private var map: some View {
        MeadowMap(patches: known, sunBearing: dance.sunBearing, highlighted: Set(dance.choices),
                  selected: ringed, dimOthers: true, onTap: tapAction)
            .aspectRatio(1, contentMode: .fit)
            .frame(maxWidth: 420, maxHeight: 420)
    }

    /// The patch with the honey ring: the player's pick, or the right one after a wrong pick.
    private var ringed: UUID? {
        if case .wrong(let answer)? = result { return answer }
        return picked
    }

    /// Nothing can be picked once the dance has been read.
    private var tapAction: ((FlowerPatch) -> Void)? {
        guard result == nil else { return nil }
        return { patch in picked = patch.id }
    }

    // MARK: Reading it

    @ViewBuilder
    private var bottom: some View {
        if let result {
            VStack(spacing: 10) {
                outcome(result)
                Button { dismiss() } label: { Text("Done") }
                    .buttonStyle(ChunkyButtonStyle(color: GameUI.Palette.green, size: .large, isWide: true))
            }
        } else {
            Button { read() } label: { Text("Read") }
                .buttonStyle(ChunkyButtonStyle(color: GameUI.Palette.green, size: .large, isWide: true))
                .disabled(picked == nil)
        }
    }

    private func read() {
        guard result == nil, let picked else { return }
        let answer: GameState.DanceRead = game.readDance(dance, pick: picked)
        withAnimation { result = answer }
    }

    @ViewBuilder
    private func outcome(_ result: GameState.DanceRead) -> some View {
        switch result {
        case .right(let bonus):
            rightAnswer(bonus)
        case .wrong(let answer):
            wrongAnswer(answer)
        case .gone:
            Text("She has stopped dancing").font(GameUI.font(16))
        }
    }

    private func rightAnswer(_ bonus: Double) -> some View {
        VStack(spacing: 4) {
            HStack(spacing: 8) {
                Image(systemName: "checkmark.circle.fill")
                    .foregroundStyle(Color.green)
                    .accessibilityLabel(Text("Right"))
                Amount(.nectar, bonus, size: 24)
            }
            .font(.title2.bold())
            if let truth = patch(dance.patchID) {
                Text(verbatim: "\(truth.flower.name), \(truth.direction)")
                    .font(GameUI.font(16))
            }
        }
    }

    @ViewBuilder
    private func wrongAnswer(_ answer: UUID) -> some View {
        if let truth = patch(answer) {
            HStack(spacing: 8) {
                Image(systemName: "xmark.circle.fill")
                    .font(.title2.bold())
                    .foregroundStyle(GameUI.Palette.red)
                    .accessibilityLabel(Text("Wrong"))
                FlowerIcon(flower: truth.flower, size: 28)
                Text(verbatim: "\(truth.flower.name), \(truth.direction)")
                    .font(GameUI.font(16))
            }
        }
    }
}
