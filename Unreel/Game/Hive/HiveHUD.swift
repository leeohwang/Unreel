import SwiftUI

/// Vigor, streak and builders on one line, then the resources, then the hive's name.
struct HiveHUD<MenuButton: View>: View {
    @EnvironmentObject private var game: GameStore
    @ObservedObject private var guide = HiveGuide.shared
    private let menu: MenuButton

    init(@ViewBuilder menu: () -> MenuButton) { self.menu = menu() }

    private var vigor: VigorLevel {
        guard let vigor = game.state.vigor, vigor.day == game.today else { return .resting }
        return vigor.level
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack(spacing: 6) {
                if guide.shows(.resources) { chips }
                Spacer(minLength: 0)
                if guide.shows(.gear) { menu }
            }
            if guide.shows(.resources) { resources }
        }
        // The hive below needs the room, so text here grows only so far.
        .dynamicTypeSize(...DynamicTypeSize.xxLarge)
    }

    @ViewBuilder
    private var resources: some View {
        let state = game.state
        HStack(spacing: 4) {
            ResourceCell(resource: .nectar, value: state.nectar, cap: state.nectarCap)
            ResourceCell(resource: .honey, value: state.honey, cap: state.honeyCap)
            ResourceCell(resource: .pollen, value: state.pollen, cap: state.pollenCap)
            ResourceCell(resource: .royalJelly, value: Double(state.royalJelly), cap: nil)
            ColonyButton { ResourceCell(resource: .bees, value: Double(state.bees), cap: Double(state.beeCap)) }
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 5)
        .background(.regularMaterial, in: Capsule())
        HStack(spacing: 6) {
            if let name = state.hiveName {
                Text(verbatim: name)
                    .font(.caption2.weight(.bold))
                    .lineLimit(1)
                    .padding(.horizontal, 9)
                    .padding(.vertical, 3)
                    .background(.regularMaterial, in: Capsule())
                    .accessibilityLabel(Text("Your hive: \(name)"))
            }
            Text("Ripening \(HiveFormat.number(state.ripenPerHourBase * vigor.multiplier)) nectar per hour")
                .font(.caption2.weight(.medium))
                .padding(.horizontal, 9)
                .padding(.vertical, 3)
                .background(.regularMaterial, in: Capsule())
        }
    }

    @ViewBuilder
    private var chips: some View {
        let state = game.state
        HiveChip(symbol: "bolt.fill", tint: Art.color(vigor)) {
            Text(verbatim: "\(vigor.name) \(HiveFormat.number(vigor.multiplier, digits: 2))x")
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("Vigor: \(vigor.name), \(HiveFormat.number(vigor.multiplier, digits: 2)) times speed"))

        HiveChip(symbol: "flame.fill", tint: .orange) { Text(verbatim: "\(state.streak.count)") }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text("Streak: \(state.streak.count) days"))

        HiveChip(symbol: "hammer.fill", tint: Art.color(.waxWorks)) {
            Text("\(state.freeBuilderTeams)/\(state.builderTeams) free")
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("Builder teams: \(state.freeBuilderTeams) of \(state.builderTeams) free"))
    }
}

private struct ResourceCell: View {
    let resource: Art.Resource
    let value: Double
    let cap: Double?

    var body: some View {
        HStack(spacing: 3) {
            ResourceIcon(resource: resource, size: 15)
                .padding(3)
                // Keeps dark icons readable in dark mode.
                .background(Art.comb, in: Circle())
            VStack(alignment: .leading, spacing: 0) {
                Text(verbatim: HiveFormat.whole(value))
                    .font(.footnote.weight(.bold).monospacedDigit())
                if let cap {
                    Text(verbatim: "/ \(HiveFormat.whole(cap))")
                        .font(.caption2.monospacedDigit())
                        .foregroundStyle(.secondary)
                }
            }
        }
        .lineLimit(1)
        .minimumScaleFactor(0.6)
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(resource.name))
        .accessibilityValue(amount)
    }

    private var amount: Text {
        guard let cap else { return Text(verbatim: HiveFormat.whole(value)) }
        return Text("\(HiveFormat.whole(value)) of \(HiveFormat.whole(cap))")
    }
}

private struct HiveChip<Content: View>: View {
    let symbol: String
    let tint: Color
    private let content: Content

    init(symbol: String, tint: Color, @ViewBuilder content: () -> Content) {
        self.symbol = symbol
        self.tint = tint
        self.content = content()
    }

    var body: some View {
        HStack(spacing: 4) {
            Image(systemName: symbol).foregroundStyle(tint)
            content
        }
        .font(.caption.weight(.semibold))
        .lineLimit(1)
        .minimumScaleFactor(0.7)
        .padding(.horizontal, 9)
        .padding(.vertical, 6)
        .background(.regularMaterial, in: Capsule())
        .overlay(Capsule().strokeBorder(tint.opacity(0.6), lineWidth: 1))
    }
}

/// A round button that floats over the hive.
struct HiveRoundButton: View {
    let symbol: String
    let label: Text
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 17, weight: .semibold))
                .foregroundStyle(Color.primary)
                .frame(width: 44, height: 44)
                .background(.regularMaterial, in: Circle())
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
    }
}

/// A short message on a rounded strip, used for banners, toasts and hints.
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
                .foregroundStyle(Art.Resource.honey.color)
                .accessibilityHidden(true)
            content
        }
        .font(.footnote.weight(.semibold))
        .multilineTextAlignment(.leading)
        .padding(.horizontal, 14)
        .padding(.vertical, 9)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 16))
        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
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
