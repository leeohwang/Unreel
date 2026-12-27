import SwiftUI

/// Words that several parts of the hive screen share.
enum HiveText {
    static let decorations: [String] = [
        String(localized: "Daisy"), String(localized: "Poppy"), String(localized: "Cornflower"), String(localized: "Clover"),
        String(localized: "Bluebells"), String(localized: "Dew bowl"), String(localized: "Pebble stack"), String(localized: "Honey lantern"),
    ]

    static func name(_ kind: StructureKind, variant: Int?) -> String {
        if kind == .decoration, let variant, let season = SeasonBook.look(ofVariant: variant) { return season.bloom.name }
        guard kind == .decoration, let variant, decorations.indices.contains(variant) else { return kind.name }
        return decorations[variant]
    }

    static func obstacle(_ look: Int) -> String {
        switch look {
        case 0: return String(localized: "Twig")
        case 1: return String(localized: "Pebble")
        case 3: return String(localized: "Rock")
        case 4: return String(localized: "Boulder")
        case 5: return String(localized: "Ruined Honey Stores")
        case 6: return String(localized: "Ruined Guard Post")
        default: return String(localized: "Leaf")
        }
    }

    static func clearTitle(_ look: Int) -> String {
        switch look {
        case 0: return String(localized: "Clear this twig")
        case 1: return String(localized: "Clear this pebble")
        case 3: return String(localized: "Clear this rock")
        case 4: return String(localized: "Clear this boulder")
        default: return String(localized: "Clear this leaf")
        }
    }

    /// Why something can't be built, upgraded or cleared, in a few words for a toast.
    static func reason(_ block: GameState.BuildBlock, for kind: StructureKind?) -> String {
        switch block {
        case .maxLevel: return String(localized: "Highest level")
        case .building: return String(localized: "Already building")
        case .noFreeBuilders: return String(localized: "Builders busy")
        case .notEnoughHoney: return String(localized: "Not enough honey")
        case .needsChamber(let level): return String(localized: "Queen's Chamber level \(level) first")
        case .needs(let missing):
            let list = StructureKind.allCases.compactMap { kind -> String? in
                guard let level = missing[kind] else { return nil }
                return "\(kind.name) \(level)"
            }
            let names = list.joined(separator: ", ")
            return String(localized: "Needs \(names)")
        case .atLimit(_, let nextAt):
            guard let nextAt else { return String(localized: "Limit reached") }
            return String(localized: "Queen's Chamber level \(nextAt) first")
        case .doesNotFit: return String(localized: "Doesn't fit")
        }
    }

    /// Whether honey is all that is missing, so the price is shown in red.
    static func isShortOfHoney(_ block: GameState.BuildBlock?) -> Bool {
        if case .notEnoughHoney? = block { return true }
        return false
    }

    /// The same in full sentences. Only spoken by VoiceOver: on screen a red price or a
    /// `HiveBlockBadge` says it.
    static func explanation(_ block: GameState.BuildBlock, for kind: StructureKind?) -> String {
        switch block {
        case .maxLevel:
            return String(localized: "This chamber is at its highest level.")
        case .building:
            return String(localized: "Builders are already working here.")
        case .noFreeBuilders:
            return String(localized: "All your builders are busy. You can start when a team is free.")
        case .notEnoughHoney(let short):
            return String(localized: "You need \(Int(short.rounded(.up)).formatted()) more honey.")
        case .needsChamber(let level):
            return String(localized: "The Queen's Chamber must reach level \(level) first.")
        case .needs(let missing):
            let list = StructureKind.allCases.compactMap { kind -> String? in
                guard let level = missing[kind] else { return nil }
                return String(localized: "\(kind.name) level \(level)")
            }
            return String(localized: "The Queen's Chamber needs these first: \(list.formatted(.list(type: .and))).")
        case .atLimit(let count, let nextAt):
            guard let nextAt else {
                return kind == .queensChamber
                    ? String(localized: "A hive has only one Queen's Chamber.")
                    : String(localized: "Your hive has all of these it can hold.")
            }
            if count == 0 { return String(localized: "The Queen's Chamber must reach level \(nextAt) first.") }
            return kind?.isInstant == true
                ? String(localized: "The Queen's Chamber must reach level \(nextAt) for more.")
                : String(localized: "The Queen's Chamber must reach level \(nextAt) for another one.")
        case .doesNotFit:
            return String(localized: "It does not fit there.")
        }
    }
}

/// A price in honey and a length of time, side by side.
struct HiveCost: View {
    let honey: Double
    let seconds: TimeInterval
    /// There is not enough honey: the price turns red.
    var isShort = false
    var size: CGFloat = 16

    var body: some View {
        HStack(spacing: size * 0.7) {
            if isShort {
                Amount(.honey, honey, isGain: false, size: size)
                    .foregroundStyle(Color(red: 1, green: 0.48, blue: 0.42))
            } else {
                Amount(.honey, honey, isGain: false, size: size)
            }
            if seconds > 0 { HiveClock(seconds: seconds, size: size) }
        }
    }
}

/// A clock and a length of time: "5m".
struct HiveClock: View {
    let seconds: TimeInterval
    var size: CGFloat = 16

    var body: some View {
        HStack(spacing: size * 0.2) {
            Image(systemName: "clock.fill").font(.system(size: size * 0.85, weight: .bold))
            Text(verbatim: GameTime.short(seconds)).font(GameUI.font(size))
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("Build time: \(HiveFormat.duration(seconds))"))
    }
}

/// A level in a blue cell, like the hive's own badge at the top left of the screen.
struct HiveLevelBadge: View {
    let level: Int
    var size: CGFloat = 34

    var body: some View {
        ZStack {
            HexShape().fill(GameUI.Palette.blue)
            HexShape().stroke(GameUI.Palette.edge, lineWidth: 2)
            Text(verbatim: "\(level)")
                .font(GameUI.font(size * 0.46))
                .foregroundStyle(.white)
                .gameOutline()
        }
        .frame(width: size, height: size * 0.95)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("Level \(level)"))
    }
}

/// What is in the way, in symbols: a lock with the chambers and levels needed, or busy
/// builders. Missing honey has no badge; its price is red instead.
struct HiveBlockBadge: View {
    let block: GameState.BuildBlock
    let kind: StructureKind?

    var body: some View {
        if !HiveText.isShortOfHoney(block) {
            content
                .font(GameUI.font(15))
                .foregroundStyle(GameUI.Palette.edge)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(Text(verbatim: HiveText.explanation(block, for: kind)))
        }
    }

    @ViewBuilder
    private var content: some View {
        switch block {
        case .maxLevel:
            Text("Max")
        case .building:
            Image(systemName: "hammer.fill")
        case .noFreeBuilders:
            HStack(spacing: 4) {
                Image(systemName: "hammer.fill")
                Text(verbatim: "0")
            }
            .foregroundStyle(GameUI.Palette.red)
        case .notEnoughHoney:
            EmptyView()
        case .needsChamber(let level):
            locked([.queensChamber: level])
        case .needs(let missing):
            locked(missing)
        case .atLimit(_, let nextAt):
            if let nextAt {
                locked([.queensChamber: nextAt])
            } else {
                Text("Max")
            }
        case .doesNotFit:
            Image(systemName: "xmark")
        }
    }

    private func locked(_ needs: [StructureKind: Int]) -> some View {
        let kinds = StructureKind.allCases.filter { needs[$0] != nil }
        return HStack(spacing: 8) {
            Image(systemName: "lock.fill")
            ForEach(kinds, id: \.self) { kind in
                HStack(spacing: 1) {
                    StructureIcon(kind: kind, level: needs[kind] ?? 1).frame(width: 32, height: 32)
                    HiveLevelBadge(level: needs[kind] ?? 1, size: 26)
                }
            }
        }
    }
}
