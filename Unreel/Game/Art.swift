import SwiftUI

/// One place that decides what every bee, structure and resource looks like.
///
/// Placeholder art is drawn from simple shapes and SF Symbols. To swap in final
/// art, add an image to Assets.xcassets with the name listed here (for example
/// "structure-honeyStores" or "resource-honey"); when an image with that name
/// exists it is used instead of the placeholder, with no code change.
enum Art {
    static func imageName(_ kind: StructureKind) -> String { "structure-\(kind.rawValue)" }
    static func imageName(_ resource: Resource) -> String { "resource-\(resource.rawValue)" }
    static let beeImageName = "bee-worker"
    static let hiveBackgroundImageName = "hive-background"

    enum Resource: String, CaseIterable {
        case nectar, honey, pollen, royalJelly, bees

        var name: String {
            switch self {
            case .nectar: return "Nectar"
            case .honey: return "Honey"
            case .pollen: return "Pollen"
            case .royalJelly: return "Royal jelly"
            case .bees: return "Bees"
            }
        }
        var symbol: String {
            switch self {
            case .nectar: return "drop.fill"
            case .honey: return "hexagon.fill"
            case .pollen: return "circle.grid.cross.fill"
            case .royalJelly: return "crown.fill"
            case .bees: return "ant.fill"
            }
        }
        var color: Color {
            switch self {
            case .nectar: return Color(red: 0.98, green: 0.80, blue: 0.35)
            case .honey: return Color(red: 0.93, green: 0.60, blue: 0.10)
            case .pollen: return Color(red: 0.95, green: 0.75, blue: 0.20)
            case .royalJelly: return Color(red: 0.70, green: 0.55, blue: 0.95)
            case .bees: return Color(red: 0.35, green: 0.25, blue: 0.10)
            }
        }
    }

    static func symbol(_ kind: StructureKind) -> String {
        switch kind {
        case .queensChamber: return "crown.fill"
        case .broodNursery: return "oval.portrait.fill"
        case .nectarCells: return "drop.fill"
        case .ripeningGallery: return "wind"
        case .honeyStores: return "hexagon.fill"
        case .waxWorks: return "hammer.fill"
        }
    }

    static func color(_ kind: StructureKind) -> Color {
        switch kind {
        case .queensChamber: return Color(red: 0.70, green: 0.55, blue: 0.95)
        case .broodNursery: return Color(red: 0.96, green: 0.86, blue: 0.70)
        case .nectarCells: return Color(red: 0.98, green: 0.80, blue: 0.35)
        case .ripeningGallery: return Color(red: 0.95, green: 0.70, blue: 0.25)
        case .honeyStores: return Color(red: 0.93, green: 0.60, blue: 0.10)
        case .waxWorks: return Color(red: 0.85, green: 0.78, blue: 0.55)
        }
    }

    static func color(_ level: VigorLevel) -> Color {
        switch level {
        case .resting: return .gray
        case .steady: return Color(red: 0.35, green: 0.65, blue: 0.45)
        case .thriving: return Color(red: 0.93, green: 0.60, blue: 0.10)
        case .peak: return Color(red: 0.70, green: 0.45, blue: 0.95)
        }
    }

    /// Warm backdrop of the game screens.
    static let comb = Color(red: 0.99, green: 0.95, blue: 0.84)
    static let combDark = Color(red: 0.16, green: 0.12, blue: 0.07)
    static let ink = Color(red: 0.25, green: 0.17, blue: 0.06)

    /// Whether final art with this name has been added to the asset catalog.
    static func hasImage(_ name: String) -> Bool { UIImage(named: name) != nil }
}

/// A resource's icon: final art if present, otherwise a tinted symbol.
struct ResourceIcon: View {
    let resource: Art.Resource
    var size: CGFloat = 18

    var body: some View {
        if Art.hasImage(Art.imageName(resource)) {
            Image(Art.imageName(resource)).resizable().scaledToFit().frame(width: size, height: size)
        } else {
            Image(systemName: resource.symbol)
                .font(.system(size: size * 0.85))
                .foregroundStyle(resource.color)
                .frame(width: size, height: size)
        }
    }
}
