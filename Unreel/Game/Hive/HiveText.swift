import SwiftUI

/// Words that several parts of the hive screen share.
enum HiveText {
    static let decorations: [String] = [
        String(localized: "Daisy"), String(localized: "Poppy"), String(localized: "Cornflower"), String(localized: "Clover"),
        String(localized: "Bluebells"), String(localized: "Dew bowl"), String(localized: "Pebble stack"), String(localized: "Honey lantern"),
    ]

    static func name(_ kind: StructureKind, variant: Int?) -> String {
        guard kind == .decoration, let variant, decorations.indices.contains(variant) else { return kind.name }
        return decorations[variant]
    }

    static func obstacle(_ look: Int) -> String {
        switch look {
        case 0: return String(localized: "Twig")
        case 1: return String(localized: "Pebble")
        default: return String(localized: "Leaf")
        }
    }

    static func clearTitle(_ look: Int) -> String {
        switch look {
        case 0: return String(localized: "Clear this twig")
        case 1: return String(localized: "Clear this pebble")
        default: return String(localized: "Clear this leaf")
        }
    }

    /// Why something can't be built, upgraded or cleared, in plain words.
    static func reason(_ block: GameState.BuildBlock, for kind: StructureKind?) -> String {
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

    var body: some View {
        HStack(spacing: 14) {
            HStack(spacing: 5) {
                ResourceIcon(resource: .honey)
                Text("\(HiveFormat.whole(honey)) honey")
            }
            if seconds > 0 {
                Label {
                    Text(verbatim: HiveFormat.duration(seconds))
                } icon: {
                    Image(systemName: "clock.fill").foregroundStyle(.secondary)
                }
                .accessibilityLabel(Text("Build time: \(HiveFormat.duration(seconds))"))
            }
        }
        .font(.subheadline.weight(.semibold))
    }
}
