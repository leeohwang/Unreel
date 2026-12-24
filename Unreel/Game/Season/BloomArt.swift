import SwiftUI

// What a bloom season looks like. Placeholder art from simple shapes; an image in
// Assets.xcassets with one of these names is used instead:
// - "bloom-snowdrop", "bloom-crocus" ... (`Bloom.key`): the flower from above.
// - "bloom-petal": the petal that fills the season's bar.
// - "structure-decoration-snowdrop-1" and "-2" ...: the season's two flowers for the
//   comb, on the canvas of the other decorations (see HiveTextures).

extension Bloom {
    var imageName: String { "bloom-\(key)" }

    var tint: Color { HiveInk(hex: color).color }

    /// How many petals the placeholder flower has.
    var petalCount: Int {
        switch plant {
        case 1: return 3
        case 3: return 12
        case 4: return 16
        case 5, 7, 12: return 5
        case 6: return 9
        case 8: return 14
        case 9: return 8
        case 10: return 4
        default: return 6
        }
    }

    /// The middle of the flower: dark where the petals are yellow or green.
    var eye: HiveInk {
        switch plant {
        case 3, 4, 7, 8, 9, 10, 11: return .bark
        default: return .nectar
        }
    }
}

extension HiveInk {
    /// From 0xRRGGBB.
    init(hex: Int) {
        self.init(CGFloat((hex >> 16) & 0xFF) / 255, CGFloat((hex >> 8) & 0xFF) / 255, CGFloat(hex & 0xFF) / 255)
    }

    var color: Color { Color(uiColor: ui) }
}

/// A season's flower seen from above.
struct BloomIcon: View {
    let bloom: Bloom
    var size: CGFloat = 24

    var body: some View {
        picture
            .frame(width: size, height: size)
            .accessibilityHidden(true)
    }

    @ViewBuilder
    private var picture: some View {
        if Art.hasImage(bloom.imageName) {
            Image(bloom.imageName).resizable().scaledToFit()
        } else {
            drawing
        }
    }

    private var drawing: some View {
        let petals: Int = bloom.petalCount
        let tint: Color = bloom.tint
        let eye: Color = bloom.eye.color
        return Canvas { context, area in
            // Drawn on a 24 x 24 grid with the origin in the middle.
            context.translateBy(x: area.width / 2, y: area.height / 2)
            context.scaleBy(x: area.width / 24, y: area.height / 24)
            let width: CGFloat = min(9, 40 / CGFloat(petals))
            let petal = Path(ellipseIn: CGRect(x: -width / 2, y: -11.2, width: width, height: 9.5))
            for i in 0..<petals {
                var turned = context
                turned.rotate(by: .degrees(360 * Double(i) / Double(petals)))
                turned.fill(petal, with: .color(tint))
                turned.stroke(petal, with: .color(Art.ink.opacity(0.7)), lineWidth: 0.9)
            }
            let middle = Path(ellipseIn: CGRect(x: -3.4, y: -3.4, width: 6.8, height: 6.8))
            context.fill(middle, with: .color(eye))
            context.stroke(middle, with: .color(Art.ink.opacity(0.8)), lineWidth: 0.9)
        }
    }
}

/// The emblem for finishing a season: its flower on a gold cell.
struct BloomEmblem: View {
    let bloom: Bloom
    var size: CGFloat = 40

    var body: some View {
        ZStack {
            HexShape().fill(GameUI.Palette.honey)
            HexShape().stroke(GameUI.Palette.edge, lineWidth: max(1.5, size * 0.05))
            BloomIcon(bloom: bloom, size: size * 0.72)
        }
        .frame(width: size, height: size * 0.9)
        .accessibilityHidden(true)
    }
}

/// One loose petal: what a season's steps are paid with.
struct PetalIcon: View {
    let bloom: Bloom
    var size: CGFloat = 18

    var body: some View {
        picture
            .frame(width: size, height: size)
            .accessibilityHidden(true)
    }

    @ViewBuilder
    private var picture: some View {
        if Art.hasImage("bloom-petal") {
            Image("bloom-petal").resizable().scaledToFit()
        } else {
            drawing
        }
    }

    private var drawing: some View {
        let tint: Color = bloom.tint
        return Canvas { context, area in
            context.scaleBy(x: area.width / 24, y: area.height / 24)
            var petal = Path()
            petal.move(to: CGPoint(x: 5, y: 22))
            petal.addCurve(to: CGPoint(x: 20, y: 3), control1: CGPoint(x: -1, y: 9), control2: CGPoint(x: 9, y: 0))
            petal.addCurve(to: CGPoint(x: 5, y: 22), control1: CGPoint(x: 26, y: 13), control2: CGPoint(x: 16, y: 23))
            petal.closeSubpath()
            context.fill(petal, with: .color(tint))
            context.stroke(petal, with: .color(GameUI.Palette.edge), lineWidth: 2)
        }
    }
}
