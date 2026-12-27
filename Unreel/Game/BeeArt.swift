import SwiftUI

/// The characters: one for every job, and the queen.
///
/// Their pictures are renders of 3D models. The models, and how to render them again,
/// are in art/bees at the top of the repository. In Assets.xcassets, all square:
///
///     bee-<look>            the whole bee in full action, looking to the right, for lists and sheets
///     bee-<look>-body       how she flies, without wings, for the hive, which beats them itself
///     bee-<look>-asleep     on the ground with its eyes shut (not the queen)
///     bee-<look>-wing-near  and -far: her wings, in place behind the body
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
