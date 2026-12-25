import SwiftUI

/// What floats over the top of the hive: the hive's badge on the left, the
/// resources stacked as bars on the right.
struct HiveHUD<Week: View>: View {
    @EnvironmentObject private var game: GameStore
    @ObservedObject private var guide = HiveGuide.shared
    /// The week's chips, under the badge.
    @ViewBuilder var week: Week

    private var vigor: VigorLevel {
        guard let vigor = game.state.vigor, vigor.day == game.today else { return .resting }
        return vigor.level
    }

    var body: some View {
        HStack(alignment: .top, spacing: 8) {
            VStack(alignment: .leading, spacing: 6) {
                if guide.shows(.resources) { badge }
                week
            }
            Spacer(minLength: 0)
            if guide.shows(.resources) { bars }
        }
        // The hive below needs the room, so text here does not grow.
        .dynamicTypeSize(.large)
    }

    // MARK: Left: who you are

    private var badge: some View {
        let state = game.state
        return VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 6) {
                ZStack {
                    HexShape().fill(GameUI.Palette.blue)
                    HexShape().stroke(GameUI.Palette.edge, lineWidth: 2.5)
                    Text(verbatim: "\(max(1, state.level(.queensChamber)))")
                        .font(GameUI.font(18)).foregroundStyle(.white).gameOutline()
                }
                .frame(width: 40, height: 38)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(Text("Queen's Chamber level \(max(1, state.level(.queensChamber)))"))
                if let bloom = state.shownEmblem {
                    BloomEmblem(bloom: bloom, size: 28)
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel(Text("\(bloom.name) emblem"))
                        .accessibilityHidden(false)
                }
                if let name = state.hiveName {
                    Text(verbatim: name)
                        .font(GameUI.font(16)).foregroundStyle(.white).gameOutline()
                        .lineLimit(1).minimumScaleFactor(0.6)
                        .frame(maxWidth: 120, alignment: .leading)
                }
            }
            // Side by side: one row less down the left edge.
            HStack(spacing: 6) {
                GameChip {
                    Image(systemName: "bolt.fill").foregroundStyle(Art.color(vigor))
                    Text(verbatim: "\(HiveFormat.number(vigor.multiplier, digits: 2))x")
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(Text("Vigor: \(vigor.name), \(HiveFormat.number(vigor.multiplier, digits: 2)) times speed"))
                GameChip {
                    Image(systemName: "flame.fill").foregroundStyle(.orange)
                    Text(verbatim: "\(state.streak.count)")
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(Text("Streak: \(state.streak.count) days"))
            }
        }
    }

    // MARK: Right: what you have

    private var bars: some View {
        let state = game.state
        return VStack(alignment: .trailing, spacing: 5) {
            // The cells hold fresh nectar and ripe honey together, so the bar counts both.
            ResourceBar(resource: .nectar, value: state.nectar + state.waiting(.honey), cap: state.nectarCap)
            ResourceBar(resource: .honey, value: state.honey, cap: state.honeyCap)
                .modifier(Landing(count: guide.collections[.honey] ?? 0))
            ResourceBar(resource: .pollen, value: state.pollen, cap: state.pollenCap)
                .modifier(Landing(count: guide.collections[.pollen] ?? 0))
            // The two that change least are small and share a row.
            HStack(spacing: 6) {
                ResourceBar(resource: .royalJelly, value: Double(state.royalJelly), cap: nil, width: 58)
                ColonyButton { ResourceBar(resource: .bees, value: Double(state.bees), cap: Double(state.beeCap), width: 84) }
                    .explores(.colony)
            }
            // The first week's arrow hangs below it.
            .zIndex(1)
            NectarFlowChip()
        }
    }
}

/// A bar swells for a moment when what the player collected lands in it.
private struct Landing: ViewModifier {
    let count: Int
    @State private var isBig = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        content
            .scaleEffect(isBig ? 1.12 : 1, anchor: .trailing)
            .onChange(of: count) { _, _ in
                guard !reduceMotion else { return }
                Task {
                    // When the pieces flying from the chamber arrive.
                    try? await Task.sleep(nanoseconds: 650_000_000)
                    withAnimation(.easeOut(duration: 0.12)) { isBig = true }
                    try? await Task.sleep(nanoseconds: 160_000_000)
                    withAnimation(.easeIn(duration: 0.2)) { isBig = false }
                }
            }
    }
}

/// A small square button that floats over the hive.
struct HiveRoundButton: View {
    let symbol: String
    let label: Text
    let action: () -> Void

    var body: some View {
        TileButton<Image>(title: nil, color: GameUI.Palette.tile, side: 46, action: action) {
            Image(systemName: symbol)
        }
        .font(.system(size: 19, weight: .heavy))
        .foregroundStyle(GameUI.Palette.edge)
        .accessibilityLabel(label)
    }
}

/// A short message on a dark strip over the world: banners and toasts.
struct HiveBanner<Content: View>: View {
    let symbol: String
    private let content: Content

    init(symbol: String, @ViewBuilder content: () -> Content) {
        self.symbol = symbol
        self.content = content()
    }

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: symbol)
                .foregroundStyle(GameUI.Palette.honey)
                .accessibilityHidden(true)
            content.foregroundStyle(.white)
        }
        .font(GameUI.font(14, weight: .bold))
        .multilineTextAlignment(.leading)
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
        .background(GameUI.Palette.track, in: Capsule())
        .overlay(Capsule().strokeBorder(GameUI.Palette.edge, lineWidth: 2))
        .dynamicTypeSize(...DynamicTypeSize.xLarge)
    }
}

/// How numbers and times are written on the hive screen.
enum HiveFormat {
    /// Rounded down, so a price never looks affordable before it is.
    static func whole(_ value: Double) -> String { Int(value.rounded(.down)).formatted() }

    static func number(_ value: Double, digits: Int = 1) -> String {
        value.formatted(.number.precision(.fractionLength(0...digits)))
    }

    /// A length of time in at most two units, such as "3 hr, 20 min".
    static func duration(_ seconds: TimeInterval) -> String {
        Duration.seconds(Int(seconds.rounded(.up)))
            .formatted(.units(allowed: [.hours, .minutes, .seconds], width: .abbreviated, maximumUnitCount: 2))
    }

    /// A countdown clock, such as "3:20:05".
    static func timeLeft(until date: Date) -> String {
        let seconds = Int(max(0, date.timeIntervalSinceNow).rounded(.up))
        return seconds >= 3600
            ? Duration.seconds(seconds).formatted(.time(pattern: .hourMinuteSecond))
            : Duration.seconds(seconds).formatted(.time(pattern: .minuteSecond))
    }
}
