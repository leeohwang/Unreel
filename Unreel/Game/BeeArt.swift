import SwiftUI

/// The characters: one for every job, and the queen.
///
/// Their pictures are renders of 3D models. The models, and how to render them again,
/// are in art/bees at the top of the repository. In Assets.xcassets, all square:
///
///     bee-<look>            the whole bee, looking to the right, for lists and sheets
///     bee-<look>-body       the same without wings, for the hive, which beats them itself
///     bee-<look>-asleep     the body with its eyes shut (not the queen)
///     bee-wing-near, -far   the wings most of them share, in place behind the body
///     bee-<look>-wing-near  and -far: wings of her own, for those with a body of their own
///     bee-face              a plain bee's face, the icon for "bees"
///     bee-dancer            the scout from above, head up
///     wasp, wasp-body, wasp-wings
enum BeeLook: String, CaseIterable {
    case nurse, builder, receiver, fanner
    case guardBee = "guard"
    case undertaker, forager, scout, drone, queen

    init(_ role: BeeRole) {
        switch role {
        case .nurse: self = .nurse
        case .builder: self = .builder
        case .receiver: self = .receiver
        case .fanner: self = .fanner
        case .guardBee: self = .guardBee
        case .undertaker: self = .undertaker
        case .forager: self = .forager
        case .scout: self = .scout
        case .drone: self = .drone
        }
    }

    var imageName: String { "bee-" + rawValue }
    var bodyImageName: String { imageName + "-body" }
    /// Built from the ground up instead of dressed: the body, the pose and the wings are hers alone.
    /// Her portrait shows the full action, and her body picture how she flies.
    var hasOwnBody: Bool { self == .builder || self == .guardBee || self == .drone }
    var asleepImageName: String { self == .queen ? bodyImageName : imageName + "-asleep" }
}

/// A character standing on its own, for lists and sheets.
struct BeePortrait: View {
    let look: BeeLook
    var size: CGFloat = 60

    var body: some View {
        Image(look.imageName)
            .resizable()
            .scaledToFit()
            .frame(width: size, height: size)
            .accessibilityHidden(true)
    }
}
