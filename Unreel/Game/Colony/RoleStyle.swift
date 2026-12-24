import SwiftUI

/// How each job looks until there is final art. Change it here and it changes everywhere.
extension BeeRole {
    /// The jobs in the order a worker takes them, then the drones.
    static let ladderOrder: [BeeRole] = Balance.roleLadder.flatMap { $0.roles } + [.drone]

    var symbol: String {
        switch self {
        case .nurse: return "heart.fill"
        case .builder: return "hammer.fill"
        case .receiver: return "tray.and.arrow.down.fill"
        case .fanner: return "wind"
        case .guardBee: return "shield.fill"
        case .undertaker: return "archivebox.fill"
        case .forager: return "leaf.fill"
        case .scout: return "binoculars.fill"
        case .drone: return "eye.fill"
        }
    }

    /// Light enough for dark ink on top.
    var tint: Color {
        switch self {
        case .nurse: return Color(red: 0.97, green: 0.68, blue: 0.74)
        case .builder: return Color(red: 0.90, green: 0.80, blue: 0.50)
        case .receiver: return Color(red: 0.97, green: 0.66, blue: 0.30)
        case .fanner: return Color(red: 0.55, green: 0.82, blue: 0.92)
        case .guardBee: return Color(red: 0.93, green: 0.52, blue: 0.48)
        case .undertaker: return Color(red: 0.70, green: 0.70, blue: 0.74)
        case .forager: return Color(red: 0.58, green: 0.80, blue: 0.46)
        case .scout: return Color(red: 0.40, green: 0.76, blue: 0.68)
        case .drone: return Color(red: 0.72, green: 0.62, blue: 0.93)
        }
    }
}

/// A role's glyph on a hexagon of its colour.
struct RoleGlyph: View {
    let role: BeeRole
    var size: CGFloat = 24

    var body: some View {
        Image(systemName: role.symbol)
            .font(.system(size: size * 0.42, weight: .heavy))
            .foregroundStyle(Art.ink)
            .frame(width: size, height: size * 0.88)
            .background {
                ZStack {
                    HexShape().fill(role.tint)
                    HexShape().stroke(GameUI.Palette.edge, lineWidth: max(1, size * 0.05))
                }
            }
            .accessibilityHidden(true)
    }
}

/// Marks something the player has not looked at yet.
struct UnreadDot: View {
    var body: some View {
        Circle()
            .fill(GameUI.Palette.red)
            .frame(width: 12, height: 12)
            .overlay(Circle().strokeBorder(.white, lineWidth: 2))
            .accessibilityHidden(true)
    }
}

/// Makes the bee count in the resource bar open the colony.
struct ColonyButton<Content: View>: View {
    @EnvironmentObject private var game: GameStore
    private let content: Content

    init(@ViewBuilder content: () -> Content) { self.content = content() }

    var body: some View {
        // During the intro, and until its day in the first week, it is only a number.
        if game.state.introDone, game.state.unlocked(.colony) {
            Button {
                let guide = HiveGuide.shared
                if guide.placement == nil { guide.openSheet = .colony }
            } label: {
                content
                    .overlay(alignment: .topTrailing) {
                        if !game.state.unreadGuideIDs.isEmpty { UnreadDot().offset(x: 2, y: -3) }
                    }
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityHint(Text("Opens the colony."))
            .firstWeekSpotlight(.colony, below: true)
        } else {
            content
        }
    }
}
