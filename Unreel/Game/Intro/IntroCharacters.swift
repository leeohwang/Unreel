import SwiftUI

/// The names of the intro's pictures.
///
/// The characters are renders of the models in art/bees. The arrow and the hand are still
/// drawn in code; add images with these names to Assets.xcassets to replace them:
///
///     intro-hunee-calm        Hunee, standing, at ease               600 x 652 px (@3x)
///     intro-hunee-alarmed     Hunee, startled, arms up               600 x 652 px
///     intro-buzzkill-taunt    Buzzkill, smug, looking to the left    600 x 652 px
///     intro-buzzkill-beaten   Buzzkill, dizzy, one wing bent         600 x 652 px
///     intro-arrow             an arrow pointing down, tip at the bottom   138 x 162 px
///     intro-hand              a pointing hand, fingertip at the top left  174 x 174 px
///
/// Hunee stands on the left and looks to the right; Buzzkill stands on the right.
enum IntroArt {
    static func imageName(_ speaker: IntroSpeaker) -> String {
        switch speaker {
        case .huneeCalm: return "intro-hunee-calm"
        case .huneeAlarmed: return "intro-hunee-alarmed"
        case .buzzkillTaunt: return "intro-buzzkill-taunt"
        case .buzzkillBeaten: return "intro-buzzkill-beaten"
        }
    }
    static let arrowName = "intro-arrow"
    static let handName = "intro-hand"
    // Looked up once, because the arrow is drawn again many times a second.
    static let hasArrow = Art.hasImage(arrowName)
    static let hasHand = Art.hasImage(handName)
}

/// Hunee or Buzzkill, in one of their poses.
struct IntroCharacter: View {
    let speaker: IntroSpeaker

    var body: some View {
        Image(IntroArt.imageName(speaker)).resizable().scaledToFit()
    }
}
